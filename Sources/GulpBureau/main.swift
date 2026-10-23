import AppKit
import SpriteKit

/// GULP · Bureau, « Grimpe à l'encoche » (voir Jeu.swift).
///
/// Trois fenêtres sur l'écran principal :
/// - le fond d'écran en gros pixels, posée juste au-dessus du vrai fond (sous les icônes, le Dock, tes fenêtres) : les
///   gouttes qui tombent sur le bureau nu le brûlent ;
/// - le jeu, transparente, au-dessus de tout : la souris passe au travers, pour que tu déplaces tes vraies fenêtres ;
/// - un petit panneau en haut à gauche : le score, « Recommencer », « Quitter ».
/// Tes apps restent là (ce sont elles, le terrain) ; le jeu ne se met pas en pause quand tu cliques ailleurs.
///
///   GulpBureau                                    jouer
///   GulpBureau --capture f.png [--secondes 30]    une image de la partie, avec un escalier de fenêtres inventées
final class FenetreBureau: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class Appli: NSObject, NSApplicationDelegate {
    private var fenetres: [NSWindow] = []
    private var jeu: SceneJeu?
    private var infos = NSTextField(labelWithString: "")
    private var signalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--capture"), i + 1 < args.count {
            let s = args.firstIndex(of: "--secondes").flatMap { Double(args[$0 + 1]) } ?? 20
            capturer(vers: args[i + 1], apres: s)
            NSApp.terminate(nil)
            return
        }
        installerMenu()
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran)
        let papier = ScenePapier(bureau: bureau)
        let scene = SceneJeu(bureau: bureau, papier: papier)
        jeu = scene

        // le fond d'écran : juste au-dessus du vrai, sous les icônes et tes fenêtres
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
        dessus.orderFront(nil)

        let panneau = construirePanneau(ecran)
        fenetres = [fond, dessus, panneau]
        scene.surInfos = { [weak self] t in
            guard let self, self.infos.stringValue != t else { return }
            self.infos.stringValue = t
        }

        NSApp.activate(ignoringOtherApps: true)
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] e in
            guard let jeu = self?.jeu else { return e }
            if e.keyCode == 53 { NSApp.terminate(nil); return nil }
            if e.keyCode == 49 { jeu.recommencer(); return nil }
            return e
        }
        // Ctrl-C dans le Terminal : on quitte proprement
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

    /// Le panneau : une pastille en verre en haut à gauche, sous la barre des menus.
    private func construirePanneau(_ ecran: NSScreen) -> NSPanel {
        let l: CGFloat = 470, h: CGFloat = 40
        let cadre = CGRect(x: ecran.visibleFrame.minX + 16, y: ecran.visibleFrame.maxY - h - 12, width: l, height: h)
        let p = NSPanel(contentRect: cadre, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let verre = NSVisualEffectView(frame: CGRect(origin: .zero, size: cadre.size))
        verre.material = .hudWindow
        verre.state = .active
        verre.wantsLayer = true
        verre.layer?.cornerRadius = h / 2
        infos.font = .systemFont(ofSize: 12.5, weight: .semibold)
        infos.textColor = .white
        let recommencer = NSButton(title: "Recommencer", target: self, action: #selector(rejouer))
        let quitter = NSButton(title: "Quitter", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        for b in [recommencer, quitter] { b.bezelStyle = .rounded; b.controlSize = .small }
        let pile = NSStackView(views: [infos, recommencer, quitter])
        pile.spacing = 10
        pile.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 10)
        pile.frame = verre.bounds
        pile.autoresizingMask = [.width, .height]
        verre.addSubview(pile)
        p.contentView = verre
        p.orderFront(nil)
        return p
    }

    @objc private func rejouer() { jeu?.recommencer() }

    private func installerMenu() {
        let menu = NSMenu()
        let app = NSMenuItem()
        menu.addItem(app)
        let sous = NSMenu()
        sous.addItem(NSMenuItem(title: "Quitter GULP", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        app.submenu = sous
        NSApp.mainMenu = menu
    }

    /// En quittant : le jeu s'efface en fondu.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard jeu != nil, !fenetres.isEmpty else { return .terminateNow }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.4
            for f in fenetres { f.animator().alphaValue = 0 }
        }, completionHandler: { NSApp.reply(toApplicationShouldTerminate: true) })
        return .terminateLater
    }

    // MARK: La capture (pour vérifier sans toucher à l'écran)

    private func capturer(vers chemin: String, apres secondes: Double) {
        let ecran = NSScreen.main ?? NSScreen.screens[0]
        let bureau = Bureau.charger(ecran)
        let papier = ScenePapier(bureau: bureau)
        let scene = SceneJeu(bureau: bureau, papier: papier)
        // un escalier de fenêtres jusqu'à l'encoche (les plus hautes devant)
        let bas = bureau.hautDock > 8 ? bureau.hautDock : 0
        let e = bureau.encoche
        var fausses: [Fenetre] = []
        let marches = 11
        for i in 0..<marches {
            let haut = i == marches - 1 ? e.minY : min(e.minY, bas + 120 * CGFloat(i + 1))
            let x0 = i == marches - 1 ? e.midX - 260 : 300 + CGFloat(i) * (e.midX - 260 - 300) / CGFloat(marches - 1)
            fausses.insert(Fenetre(id: 100 + i, cadre: CGRect(x: x0, y: bas, width: 560, height: haut - bas)), at: 0)
        }
        scene.fenetresFictives = fausses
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
        let k = CGFloat(w) / bureau.taille.width
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        ctx.draw(a, in: CGRect(x: 0, y: 0, width: w, height: h))
        // les fenêtres inventées, en gris clair, sous le jeu
        for fe in fausses.reversed() {
            let r = CGRect(x: fe.cadre.minX * k, y: fe.cadre.minY * k, width: fe.cadre.width * k, height: fe.cadre.height * k)
            ctx.setFillColor(CGColor(gray: 0.93, alpha: 1))
            ctx.fill(r)
            ctx.setFillColor(CGColor(gray: 0.82, alpha: 1))
            ctx.fill(CGRect(x: r.minX, y: r.maxY - 28 * k, width: r.width, height: 28 * k))
            ctx.setStrokeColor(CGColor(gray: 0.6, alpha: 1))
            ctx.stroke(r, width: 1)
        }
        ctx.draw(b, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.25))
        ctx.fill(CGRect(x: 0, y: CGFloat(h) - bureau.barreMenus * k, width: CGFloat(w), height: bureau.barreMenus * k))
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
