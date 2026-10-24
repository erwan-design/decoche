import AppKit
import SpriteKit

/// Décoche, ex-GULP · Bureau (voir Jeu.swift) : un combat contre le monstre de l'encoche, sur ton vrai bureau.
///
/// Une fenêtre sur l'écran principal : le jeu, transparent, au-dessus de tout (même de la barre des menus, pour que le
/// monstre sorte de l'encoche) ; la souris passe au travers, sauf quand le menu est ouvert. Ton vrai bureau reste
/// dessous (un Aerial continue de bouger). Au lancement, les autres apps sont masquées ; elles reviennent en quittant.
/// Un mini menu (Menu.swift) : au lancement (Jouer), à la fin d'une partie (Rejouer), sur échap (Reprendre).
/// Ne jamais bloquer le Mac (Erwan s'est retrouvé coincé, 24/10) :
/// - échap ouvre le menu (reprendre, recommencer, fermer) ; Fermer (⌘W) efface le jeu mais Décoche reste dans le Dock
///   (un clic sur son icône le rouvre, sur l'accueil) ; ⌘Q quitte vraiment ;
/// - si tu cliques ailleurs, le jeu s'efface, se met en pause sur son menu et te rend tes apps ; un clic sur Décoche dans
///   le Dock le ramène ;
/// - en quittant, on n'attend pas la fin du fondu (en arrière-plan, elle n'arrive jamais) : un minuteur répond.
///
///   Decoche                                       jouer (← → ↑ ou Q D Z, espace pour lancer un curseur ; échap : le menu)
///   Decoche --capture f.png [--secondes 30]       une image de la partie jouée par le robot, sans rien afficher
///           [--menu]                              … avec le menu d'échap par-dessus
///           [--fin 1.2] [--passif]                … 1,2 s après la fin de la partie (passif : le robot ne fait rien)
///   Decoche --vitrine f.png --fond …              une image pour le store, sur un MacBook à encoche (Vitrine.swift)
///           [--difficulte facile|normal|difficile]  … (capture et vitrine) à cette difficulté, sans changer le choix enregistré
final class FenetreBureau: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class Appli: NSObject, NSApplicationDelegate {
    private var fenetre: NSWindow?
    private var jeu: SceneJeu?
    private var vueJeu: SKView?
    private var bureau: Bureau?
    private let menu = MenuPause()
    private enum Moment { case accueil, pause, fin }
    private var moment = Moment.accueil
    private var signalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        Difficulte.depuisArguments()
        if let i = args.firstIndex(of: "--vitrine"), i + 1 < args.count {
            Vitrine.capturer(vers: args[i + 1])
            NSApp.terminate(nil)
            return
        }
        if let i = args.firstIndex(of: "--capture"), i + 1 < args.count {
            let s = args.firstIndex(of: "--secondes").flatMap { Double(args[$0 + 1]) } ?? 20
            capturer(vers: args[i + 1], apres: s)
            NSApp.terminate(nil)
            return
        }
        installerMenu()
        installerChrono()
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran, avecFond: false)
        self.bureau = bureau

        // le jeu : au-dessus de tout ; la souris passe au travers (sauf menu ouvert)
        let f = FenetreBureau(contentRect: ecran.frame, styleMask: .borderless, backing: .buffered, defer: false)
        f.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        f.isOpaque = false
        f.backgroundColor = .clear
        f.hasShadow = false
        f.ignoresMouseEvents = true
        f.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        f.isReleasedWhenClosed = false
        f.setFrame(ecran.frame, display: true)
        let conteneur = NSView(frame: CGRect(origin: .zero, size: ecran.frame.size))
        let vue = SKView(frame: conteneur.bounds)
        vue.allowsTransparency = true
        vue.autoresizingMask = [.width, .height]
        conteneur.addSubview(vue)
        menu.isHidden = true
        menu.valider = { [weak self] c in self?.choix(c) }
        menu.changerDifficulte = { [weak self] d in
            // retenue pour la suite ; à l'accueil, la partie qui attend prend la nouvelle difficulté
            Difficulte.actuelle = d
            if self?.moment == .accueil {
                self?.nouvellePartie(accueil: true)
                self?.menu.phrase(Record.accueil(d))
            }
        }
        conteneur.addSubview(menu)
        f.contentView = conteneur
        vueJeu = vue
        fenetre = f
        let demo = args.contains("--demo")
        nouvellePartie(accueil: !demo, demo: demo)

        NSApp.hideOtherApplications(nil)
        NSApp.activate(ignoringOtherApps: true)
        f.makeKeyAndOrderFront(nil)
        if !demo { ouvrirMenu(.accueil) }

        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] e in
            self?.clavier(e)
            return nil
        }
        // Ctrl-C dans le Terminal : on quitte proprement (les apps reviennent)
        signal(SIGINT, SIG_IGN)
        let src = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        src.setEventHandler { NSApp.terminate(nil) }
        src.resume()
        signalSource = src
    }

    private func nouvellePartie(accueil: Bool, demo: Bool = false) {
        guard let bureau, let vueJeu else { return }
        let scene = SceneJeu(bureau: bureau, accueil: accueil)
        scene.robot = demo
        scene.finie = { [weak self] in self?.ouvrirMenu(.fin) }
        jeu = scene
        vueJeu.presentScene(scene)
    }

    // MARK: Le clavier et le menu

    private var menuOuvert: Bool { !menu.isHidden }

    private func clavier(_ e: NSEvent) {
        guard let jeu else { return }
        if e.type == .keyDown, e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "q" {
            NSApp.terminate(nil)
            return
        }
        if e.type == .keyDown, e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "w" {
            fermer()
            return
        }
        if menuOuvert {
            guard e.type == .keyDown else { return }
            switch e.keyCode {
            case _ where Clavier.haut.contains(e.keyCode): menu.monter()
            case _ where Clavier.bas.contains(e.keyCode): menu.descendre()
            case _ where Clavier.gauche.contains(e.keyCode): menu.difficulteVoisine(-1)
            case _ where Clavier.droite.contains(e.keyCode): menu.difficulteVoisine(1)
            case 49, 36, 76: if !e.isARepeat { choix(menu.choisi) }
            case 53: if !e.isARepeat, moment == .pause { choix(.reprendre) }
            default: break
            }
            return
        }
        if e.type == .keyDown {
            if e.keyCode == 53 { ouvrirMenu(.pause); return }
            jeu.touches.insert(e.keyCode)
        } else {
            jeu.touches.remove(e.keyCode)
        }
    }

    private func ouvrirMenu(_ m: Moment) {
        guard let jeu, let fenetre, !menuOuvert else { return }
        moment = m
        jeu.touches = []
        jeu.enPause = m == .pause
        let centre = NSPoint(x: fenetre.frame.width / 2, y: fenetre.frame.height / 2)
        switch m {
        case .accueil: menu.montrer(Record.accueil(.actuelle), [.jouer, .fermer], centre: centre, difficulte: .actuelle)
        case .pause: menu.montrer("Pause", [.reprendre, .recommencer, .fermer], centre: centre)
        case .fin: menu.montrer(jeu.bilan, [.rejouer, .fermer], centre: centre, difficulte: .actuelle)
        }
        menu.alphaValue = 0
        menu.isHidden = false
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.16
            menu.animator().alphaValue = 1
        }
        fenetre.ignoresMouseEvents = false
    }

    private func fermerMenu() {
        menu.isHidden = true
        fenetre?.ignoresMouseEvents = true
        jeu?.enPause = false
    }

    private func choix(_ c: MenuPause.Choix) {
        guard let jeu else { return }
        switch c {
        case .jouer:
            fermerMenu()
            jeu.demarrer()
        case .reprendre:
            fermerMenu()
        case .rejouer, .recommencer:
            fermerMenu()
            nouvellePartie(accueil: false)
        case .fermer:
            fermer()
        }
    }

    // MARK: Le chrono, dans la barre des menus

    /// Le chrono de la partie (Record.swift) : dans la vraie barre des menus, juste à droite de l'encoche où vit le
    /// monstre. Il court pendant la partie, s'arrête à la fin et passe au rouge quand le record est dépassé ; son menu dit
    /// le record à battre. Caché à l'accueil et quand le jeu est fermé.
    private var chrono: NSStatusItem?
    private var minuterie: Timer?

    private func installerChrono() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.isVisible = false
        let m = NSMenu()
        m.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        item.menu = m
        chrono = item
        minuterie = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.majChrono() }
        }
    }

    private func majChrono() {
        guard let chrono else { return }
        guard !ferme, let jeu, let s = jeu.chronoSecondes else { chrono.isVisible = false; return }
        chrono.isVisible = true
        let record = jeu.recordSecondes
        let depasse = record.map { s > $0 } ?? false
        chrono.button?.attributedTitle = NSAttributedString(string: Record.chrono(s), attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium),
            .foregroundColor: depasse ? NSColor.systemRed : NSColor.labelColor])
        chrono.menu?.items.first?.title = record.map { "Record à battre (\(jeu.difficulte.titre)) : \(Record.duree($0))" }
            ?? "Pas encore de record (\(jeu.difficulte.titre))"
    }

    // MARK: Fermer sans quitter

    /// Vrai quand le jeu est fermé mais Décoche toujours ouvert (dans le Dock).
    private var ferme = false

    /// Fermer : le jeu s'efface et tes apps reviennent ; Décoche reste dans le Dock.
    private func fermer() {
        guard let fenetre else { return }
        ferme = true
        menu.isHidden = true
        jeu?.touches = []
        jeu?.enPause = true
        fenetre.orderOut(nil)
        NSApp.unhideAllApplications(nil)
        NSApp.hide(nil)
    }

    /// Un clic sur son icône dans le Dock : le jeu revient, sur l'accueil.
    private func rouvrir() {
        guard ferme, let fenetre else { return }
        ferme = false
        nouvellePartie(accueil: true)
        fenetre.alphaValue = 1
        NSApp.hideOtherApplications(nil)
        fenetre.makeKeyAndOrderFront(nil)
        ouvrirMenu(.accueil)
    }

    private func installerMenu() {
        let menu = NSMenu()
        let app = NSMenuItem()
        menu.addItem(app)
        let sous = NSMenu()
        sous.addItem(NSMenuItem(title: "Quitter Décoche", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        app.submenu = sous
        NSApp.mainMenu = menu
    }

    // MARK: Ne jamais bloquer le Mac

    /// En quittant : le jeu s'efface en fondu, puis les apps reviennent. La réponse vient d'un minuteur (la fin d'un
    /// fondu n'arrive jamais quand l'app est en arrière-plan : vérifié le 24/10).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let fenetre, jeu != nil else { return .terminateNow }
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.3
            fenetre.animator().alphaValue = 0
        }
        let t = Timer(timeInterval: 0.32, repeats: false) { _ in NSApp.reply(toApplicationShouldTerminate: true) }
        RunLoop.main.add(t, forMode: .common)
        RunLoop.main.add(t, forMode: .modalPanel)
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        if jeu != nil { NSApp.unhideAllApplications(nil) }
    }

    /// Tu as cliqué ailleurs : le jeu s'efface, en pause sur son menu, et tes apps reviennent.
    func applicationDidResignActive(_ notification: Notification) {
        guard jeu != nil, !ferme else { return }
        ouvrirMenu(.pause)
        menu.alphaValue = 1
        fenetre?.alphaValue = 0
        fenetre?.ignoresMouseEvents = true
        NSApp.unhideAllApplications(nil)
    }

    /// De retour sur Décoche (son icône dans le Dock) : le jeu revient, sur son menu ; tes apps se masquent de nouveau.
    func applicationDidBecomeActive(_ notification: Notification) {
        if ferme { rouvrir(); return }
        guard let fenetre, jeu != nil else { return }
        if fenetre.alphaValue < 1 {
            NSApp.hideOtherApplications(nil)
            NSAnimationContext.runAnimationGroup { c in
                c.duration = 0.25
                fenetre.animator().alphaValue = 1
            }
        }
        fenetre.ignoresMouseEvents = !menuOuvert
        fenetre.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if ferme { rouvrir() } else { fenetre?.makeKeyAndOrderFront(nil) }
        return true
    }

    // MARK: La capture (pour vérifier sans toucher à l'écran)

    private func capturer(vers chemin: String, apres secondes: Double) {
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran, avecFond: true)
        let scene = SceneJeu(bureau: bureau)
        scene.robot = true
        let cadre = CGRect(origin: .zero, size: bureau.taille)
        let f = NSWindow(contentRect: cadre.offsetBy(dx: -40000, dy: 0), styleMask: .borderless, backing: .buffered, defer: false)
        let v = SKView(frame: cadre)
        v.allowsTransparency = true
        f.contentView = v
        v.presentScene(scene)
        v.isPaused = true
        let args = CommandLine.arguments
        scene.robotPassif = args.contains("--passif")
        if let i = args.firstIndex(of: "--fin"), i + 1 < args.count, let x = Double(args[i + 1]) {
            scene.simulerFin(apres: x)
        } else {
            scene.simuler(secondes)
        }
        print(scene.resume)
        guard let b = v.texture(from: scene)?.cgImage() else {
            print("capture impossible"); return
        }
        // le fond d'écran (celui que le système affiche), puis le jeu par-dessus
        let w = b.width, h = b.height
        let k = CGFloat(w) / bureau.taille.width
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        ctx.draw(bureau.fond, in: CGRect(x: 0, y: 0, width: w, height: h))
        // la barre des menus et le Dock, en silhouettes, pour juger de la place
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.25))
        ctx.fill(CGRect(x: 0, y: CGFloat(h) - bureau.barreMenus * k, width: CGFloat(w), height: bureau.barreMenus * k))
        if bureau.hautDock > 8 {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.22))
            let dw = min(CGFloat(w) * 0.6, 1400 * k)
            ctx.fill(CGRect(x: (CGFloat(w) - dw) / 2, y: 4 * k, width: dw, height: (bureau.hautDock - 8) * k))
        }
        ctx.draw(b, in: CGRect(x: 0, y: 0, width: w, height: h))
        if CommandLine.arguments.contains("--menu") {
            // le menu d'échap au centre (sans le flou du verre, que seul l'écran sait faire : un voile sombre à la place)
            let m = MenuPause()
            let fini = scene.phase == .gagne || scene.phase == .perdu
            m.montrer(fini ? scene.bilan : "Pause", fini ? [.rejouer, .fermer] : [.reprendre, .recommencer, .fermer], centre: .zero,
                      difficulte: fini ? .actuelle : nil)
            // ses vrais calques, tels que l'écran les compose (coins compris), dans une fenêtre hors écran ; seul le flou du
            // verre, que seul l'écran sait faire, est remplacé par un gris sombre
            let hors = NSWindow(contentRect: CGRect(x: -40000, y: 0, width: m.bounds.width, height: m.bounds.height),
                                styleMask: .borderless, backing: .buffered, defer: false)
            hors.contentView?.addSubview(m)
            m.setFrameOrigin(.zero)
            m.layoutSubtreeIfNeeded()
            hors.orderFrontRegardless()
            m.display()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            CATransaction.flush()
            let e: CGFloat = 2
            let mc = CGContext(data: nil, width: Int(m.bounds.width * e), height: Int(m.bounds.height * e), bitsPerComponent: 8,
                               bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            mc.scaleBy(x: e, y: e)
            mc.setFillColor(CGColor(gray: 0.12, alpha: 0.82))
            mc.addPath(CGPath(roundedRect: m.bounds, cornerWidth: 22, cornerHeight: 22, transform: nil))
            mc.fillPath()
            m.layer?.render(in: mc)
            let r = CGRect(x: (CGFloat(w) - m.bounds.width * k) / 2, y: (CGFloat(h) - m.bounds.height * k) / 2,
                           width: m.bounds.width * k, height: m.bounds.height * k)
            if let c = mc.makeImage() { ctx.draw(c, in: r) }
        }
        let image = ctx.makeImage()!
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: chemin))
        print("capture : \(chemin)")
    }
}

let app = NSApplication.shared
let appli = Appli()
app.delegate = appli
app.setActivationPolicy(.regular)
app.run()
