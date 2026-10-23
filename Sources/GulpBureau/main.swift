import AppKit
import SpriteKit

/// GULP · Bureau (exploration du 23/10, Erwan : « sur les nouveaux Mac il y a une encoche… le monstre en haut, le jeu
/// sur le bureau, il mange les pixels du fond d'écran, et nous on le détruit avec des lasers ; garder le réalisme du
/// bureau, jouer directement dessus »).
///
/// Deux fenêtres sans bord sur l'écran principal :
/// - le fond d'écran en gros pixels, posée juste au-dessus du vrai fond : les icônes du bureau, le Dock, la barre des
///   menus et tes fenêtres restent par-dessus, ce sont les vrais ;
/// - le jeu, transparente, au-dessus de tout (même de la barre des menus, pour que le monstre sorte de l'encoche).
/// Au lancement, les autres apps sont masquées (le bureau est dégagé) ; elles reviennent en quittant.
///
///   GulpBureau                     jouer
///   GulpBureau --sans-cacher       sans masquer les autres apps
///   GulpBureau --capture f.png [--secondes 8]   une image de la partie jouée par le robot, sans rien afficher
final class FenetreBureau: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class Appli: NSObject, NSApplicationDelegate {
    private var fenetres: [NSWindow] = []
    private var jeu: SceneJeu?
    private var cacher = true
    private var signalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--capture"), i + 1 < args.count {
            let s = args.firstIndex(of: "--secondes").flatMap { Double(args[$0 + 1]) } ?? 8
            capturer(vers: args[i + 1], apres: s)
            NSApp.terminate(nil)
            return
        }
        cacher = !args.contains("--sans-cacher")
        installerMenu()
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran)
        let papier = ScenePapier(bureau: bureau)
        let scene = SceneJeu(bureau: bureau, papier: papier)
        scene.robot = args.contains("--demo")
        jeu = scene

        // le fond d'écran : juste au-dessus du vrai, sous les icônes du bureau
        let niveauFond = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        let fond = fenetre(ecran.frame, niveau: niveauFond, opaque: true)
        let vueFond = SKView(frame: CGRect(origin: .zero, size: ecran.frame.size))
        vueFond.presentScene(papier)
        fond.contentView = vueFond
        // un fondu depuis le vrai fond : l'image figée (d'un Aerial qui bouge) ne saute pas aux yeux
        fond.alphaValue = 0
        fond.orderFront(nil)
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.9
            fond.animator().alphaValue = 1
        }

        // le jeu : au-dessus de tout, la souris passe au travers
        let dessus = fenetre(ecran.frame, niveau: NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1), opaque: false)
        let vueJeu = SKView(frame: CGRect(origin: .zero, size: ecran.frame.size))
        vueJeu.allowsTransparency = true
        vueJeu.presentScene(scene)
        dessus.contentView = vueJeu
        fenetres = [fond, dessus]

        if cacher { NSApp.hideOtherApplications(nil) }
        NSApp.activate(ignoringOtherApps: true)
        dessus.makeKeyAndOrderFront(nil)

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

    private func fenetre(_ cadre: CGRect, niveau: NSWindow.Level, opaque: Bool) -> NSWindow {
        let f = FenetreBureau(contentRect: cadre, styleMask: .borderless, backing: .buffered, defer: false)
        f.level = niveau
        f.isOpaque = opaque
        f.backgroundColor = opaque ? .black : .clear
        f.hasShadow = false
        f.ignoresMouseEvents = true
        f.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        f.isReleasedWhenClosed = false
        f.setFrame(cadre, display: true)
        return f
    }

    private func clavier(_ e: NSEvent) {
        guard let jeu else { return }
        if e.type == .keyDown {
            if e.keyCode == 53 { NSApp.terminate(nil); return }
            if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "q" { NSApp.terminate(nil); return }
            if e.keyCode == 49, !e.isARepeat { jeu.recommencer() }
            jeu.touches.insert(e.keyCode)
        } else {
            jeu.touches.remove(e.keyCode)
        }
    }

    private func installerMenu() {
        let menu = NSMenu()
        let app = NSMenuItem()
        menu.addItem(app)
        let sous = NSMenu()
        sous.addItem(NSMenuItem(title: "Quitter GULP", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        app.submenu = sous
        NSApp.mainMenu = menu
    }

    /// En quittant : le jeu s'efface en fondu, puis les apps reviennent.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard jeu != nil, let premiere = fenetres.first else { return .terminateNow }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.5
            for f in fenetres { f.animator().alphaValue = 0 }
        }, completionHandler: {
            _ = premiere
            NSApp.reply(toApplicationShouldTerminate: true)
        })
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        if cacher, jeu != nil { NSApp.unhideAllApplications(nil) }
    }

    func applicationDidResignActive(_ notification: Notification) {
        jeu?.touches = []
        jeu?.enPause = true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        jeu?.enPause = false
        fenetres.last?.makeKeyAndOrderFront(nil)
    }

    // MARK: La capture (pour vérifier sans toucher à l'écran)

    private func capturer(vers chemin: String, apres secondes: Double) {
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran)
        let papier = ScenePapier(bureau: bureau)
        let scene = SceneJeu(bureau: bureau, papier: papier)
        scene.robot = true
        scene.robotSansTir = CommandLine.arguments.contains("--sans-tir")
        let cadre = CGRect(origin: .zero, size: bureau.taille)
        let f = NSWindow(contentRect: cadre.offsetBy(dx: -40000, dy: 0), styleMask: .borderless, backing: .buffered, defer: false)
        let conteneur = NSView(frame: cadre)
        let v1 = SKView(frame: cadre), v2 = SKView(frame: cadre)
        v2.allowsTransparency = true
        conteneur.addSubview(v1)
        conteneur.addSubview(v2)
        f.contentView = conteneur
        v1.presentScene(papier)
        v2.presentScene(scene)
        v1.isPaused = true
        v2.isPaused = true
        scene.simuler(secondes)
        print(scene.resume)
        guard let a = v1.texture(from: papier)?.cgImage(), let b = v2.texture(from: scene)?.cgImage() else {
            print("capture impossible"); return
        }
        let w = a.width, h = a.height
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        ctx.draw(a, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(b, in: CGRect(x: 0, y: 0, width: w, height: h))
        // la barre des menus et le Dock, en silhouettes, pour juger de la place
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.25))
        let k = CGFloat(w) / bureau.taille.width
        ctx.fill(CGRect(x: 0, y: CGFloat(h) - bureau.barreMenus * k, width: CGFloat(w), height: bureau.barreMenus * k))
        if bureau.hautDock > 8 {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.22))
            let dw = min(CGFloat(w) * 0.5, 900 * k)
            ctx.fill(CGRect(x: (CGFloat(w) - dw) / 2, y: 4 * k, width: dw, height: (bureau.hautDock - 8) * k))
        }
        let image = ctx.makeImage()!
        let rep = NSBitmapImageRep(cgImage: image)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: chemin))
        print("capture : \(chemin) (\(w)×\(h)) · encoche \(bureau.vraie ? "vraie" : "fabriquée") · fond \(Int(papier.reste * 100)) %")
    }
}

let app = NSApplication.shared
let appli = Appli()
app.delegate = appli
app.setActivationPolicy(.regular)
app.run()
