import AppKit
import Metal
import SpriteKit

/// Les visuels du store (24/10) : la partie jouée par le robot, sur un MacBook à encoche de 1440 × 900 pt rendu net
/// (×2 : les 2880 × 1800 du Mac App Store ; ×4 pour les gros plans), sur un de nos fonds d'écran (outils/fonds.swift ;
/// pas d'Aerial d'Apple sur une image publique), avec un Dock fait des apps d'Apple (pas d'apps tierces), la barre des
/// menus et l'encoche dessinées. L'image sort sans texte : outils/store.swift fait la mise en page.
///
///   Decoche --vitrine f.png --fond build/vitrine/fonds/crepuscule.png [--echelle 2] [--secondes 30]
///           [--fin 1.3] [--passif] [--boost geant|viseur|roue|bazooka [--avant 2.5]]
///           [--bonus geant|viseur|roue|bazooka|plus|membre] [--film 30 0.1]
enum Vitrine {
    /// Le Dock imposé pendant la vitrine (sinon celui du Mac) : ses apps et la taille de ses icônes.
    static var apps: [String]?
    static var tuile: CGFloat?

    static let appsApple = ["/Applications/Safari.app", "/System/Applications/Messages.app", "/System/Applications/Mail.app",
                            "/System/Applications/Maps.app", "/System/Applications/Photos.app",
                            "/System/Applications/FaceTime.app", "/System/Applications/Calendar.app",
                            "/System/Applications/Notes.app", "/System/Applications/Music.app",
                            "/System/Applications/App Store.app", "/System/Applications/System Settings.app"]

    /// Un MacBook Air 13 pouces : 1440 × 900 pt, l'encoche de 188 × 32 pt, la barre des menus à sa hauteur.
    static let taille = CGSize(width: 1440, height: 900)
    static let barre: CGFloat = 32
    static let encoche = CGRect(x: 720 - 94, y: 900 - 32, width: 188, height: 32)

    static func capturer(vers chemin: String) {
        let args = CommandLine.arguments
        func valeur(_ nom: String) -> String? { args.firstIndex(of: nom).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        let echelle = CGFloat(valeur("--echelle").flatMap { Double($0) } ?? 2)
        apps = appsApple.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }   // Safari est un lien
        tuile = 56
        let pixels = CGSize(width: taille.width * echelle, height: taille.height * echelle)
        guard let source = valeur("--fond").flatMap({ Bureau.imageFichier(URL(fileURLWithPath: $0)) }),
              let fond = Bureau.remplir(source, pixels) else {
            print("vitrine : --fond image.png manquant (swift outils/fonds.swift)"); return
        }
        let bureau = Bureau(ecran: NSScreen.main ?? NSScreen.screens[0], taille: taille, encoche: encoche, vraie: true,
                            hautDock: tuile! + 14, barreMenus: barre, fond: fond)
        let scene = SceneJeu(bureau: bureau)
        scene.robot = true
        scene.robotPassif = args.contains("--passif")
        if let x = valeur("--fin").flatMap({ Double($0) }) {
            scene.simulerFin(apres: x)
        } else {
            let t = valeur("--secondes").flatMap { Double($0) } ?? 20
            if let b = valeur("--bonus") {
                // un bonus posé sur le Dock juste avant l'image
                scene.simuler(max(0, t - 0.35))
                scene.poserBonus(b)
                scene.simuler(min(t, 0.35))
            } else if let b = valeur("--boost") {
                // le boost ramassé juste avant l'image (--avant : combien de secondes avant ; sa bulle dure 1,5 s)
                let avant = valeur("--avant").flatMap { Double($0) } ?? 2.5
                scene.simuler(max(0, t - avant))
                scene.offrir(b)
                scene.simuler(min(t, avant))
            } else {
                scene.simuler(t)
            }
        }
        print(scene.resume)
        scene.enPause = true
        // --film n pas : n images de la même partie, une toutes les `pas` secondes (chemin-001.png…), pour juger un
        // mouvement ; sinon une seule image
        if let i = args.firstIndex(of: "--film"), i + 2 < args.count, let n = Int(args[i + 1]), let pas = Double(args[i + 2]) {
            let base = (chemin as NSString).deletingPathExtension
            for k in 1...n {
                ecrire(composer(scene, fond, echelle, pixels), String(format: "%@-%03d.png", base, k))
                print(String(format: "%03d · ", k) + scene.resume)
                scene.simuler(pas)
            }
            print("vitrine : \(n) images (\(base)-001… )")
            return
        }
        ecrire(composer(scene, fond, echelle, pixels), chemin)
        print("vitrine : \(chemin) (\(Int(pixels.width)) × \(Int(pixels.height)))")
    }

    /// L'image : le fond, la barre des menus et le Dock, le jeu par-dessus, l'encoche et les coins de l'écran.
    private static func composer(_ scene: SceneJeu, _ fond: CGImage, _ echelle: CGFloat, _ pixels: CGSize) -> CGImage {
        let jeu = rendre(scene, pixels)
        let w = Int(pixels.width), h = Int(pixels.height)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        let tout = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.draw(fond, in: tout)
        ctx.saveGState()
        ctx.scaleBy(x: echelle, y: echelle)
        clair = luminance(fond) > 0.55
        barreDesMenus(ctx)
        dock(ctx, scene)
        ctx.restoreGState()
        ctx.draw(jeu, in: tout)
        ctx.saveGState()
        ctx.scaleBy(x: echelle, y: echelle)
        materiel(ctx)
        ctx.restoreGState()
        return ctx.makeImage()!
    }

    private static func ecrire(_ image: CGImage, _ chemin: String) {
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: chemin))
    }

    /// La scène rendue par Metal à la taille voulue (une SKView n'en sort qu'à l'échelle de l'écran).
    private static func rendre(_ scene: SKScene, _ pixels: CGSize) -> CGImage {
        let device = MTLCreateSystemDefaultDevice()!
        let rendu = SKRenderer(device: device)
        scene.scaleMode = .fill
        rendu.scene = scene
        let w = Int(pixels.width), h = Int(pixels.height)
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        let texture = device.makeTexture(descriptor: desc)!
        let passe = MTLRenderPassDescriptor()
        passe.colorAttachments[0].texture = texture
        passe.colorAttachments[0].loadAction = .clear
        passe.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        passe.colorAttachments[0].storeAction = .store
        let commandes = device.makeCommandQueue()!.makeCommandBuffer()!
        rendu.update(atTime: 0)
        rendu.render(withViewport: CGRect(origin: .zero, size: pixels), commandBuffer: commandes, renderPassDescriptor: passe)
        commandes.commit()
        commandes.waitUntilCompleted()
        var octets = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&octets, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let ctx = CGContext(data: &octets, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        return ctx.makeImage()!
    }

    // MARK: Le Mac autour du jeu

    /// Un fond clair : la barre des menus écrit en noir et le Dock s'éclaircit, comme sur le Mac.
    private static var clair = false

    /// La luminosité moyenne d'une image (0 noir, 1 blanc).
    private static func luminance(_ i: CGImage) -> CGFloat {
        var p = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .medium
        ctx.draw(i, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (0.2126 * CGFloat(p[0]) + 0.7152 * CGFloat(p[1]) + 0.0722 * CGFloat(p[2])) / 255
    }

    /// La barre des menus de macOS 26 (transparente) : la pomme, Décoche, et à droite le Wi-Fi, la batterie, l'heure.
    private static func barreDesMenus(_ ctx: CGContext) {
        let y = taille.height - barre
        let ombre = NSShadow()
        ombre.shadowColor = NSColor(white: 0, alpha: clair ? 0 : 0.35)
        let encre: NSColor = clair ? NSColor(white: 0.08, alpha: 1) : .white
        ombre.shadowBlurRadius = 3
        ombre.shadowOffset = NSSize(width: 0, height: -0.5)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        func texte(_ s: String, _ x: CGFloat, gras: Bool = false, aDroite: Bool = false) -> CGFloat {
            let a = NSAttributedString(string: s, attributes: [
                .font: NSFont.systemFont(ofSize: 13.5, weight: gras ? .bold : .medium),
                .foregroundColor: encre, .shadow: ombre])
            let l = a.size().width
            a.draw(at: NSPoint(x: aDroite ? x - l : x, y: y + (barre - a.size().height) / 2))
            return l
        }
        func symbole(_ nom: String, _ x: CGFloat, _ hauteur: CGFloat = 14) -> CGFloat {
            let config = NSImage.SymbolConfiguration(pointSize: hauteur, weight: .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [encre]))
            guard let i = NSImage(systemSymbolName: nom, accessibilityDescription: nil)?.withSymbolConfiguration(config)
            else { return 0 }
            let s = i.size
            ombre.set()
            i.draw(in: NSRect(x: x - s.width, y: y + (barre - s.height) / 2, width: s.width, height: s.height))
            return s.width
        }
        var x: CGFloat = 20
        x += symbole("apple.logo", x + 15, 15) + 6
        x += texte("Décoche", x + 12, gras: true)
        var d = taille.width - 16
        d -= texte("ven. 24 oct.  21:41", d, aDroite: true) + 18
        d -= symbole("switch.2", d) + 18
        d -= symbole("wifi", d) + 18
        _ = symbole("battery.75percent", d, 13)
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Le Dock de verre, aligné sur celui du jeu : le Finder, les apps, le séparateur, Téléchargements, la Corbeille
    /// (sauf quand elle s'est soulevée pour la tête : c'est le jeu qui la dessine).
    private static func dock(_ ctx: CGContext, _ scene: SceneJeu) {
        let t = tuile ?? 56, pas = scene.pasDock
        let fond = CGRect(x: scene.dockMin - 4, y: 4, width: scene.dockMax - scene.dockMin + 8, height: t + 14)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 14, color: CGColor(gray: 0, alpha: clair ? 0.12 : 0.25))
        ctx.addPath(CGPath(roundedRect: fond, cornerWidth: 22, cornerHeight: 22, transform: nil))
        ctx.setFillColor(CGColor(gray: 1, alpha: clair ? 0.5 : 0.24))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(CGPath(roundedRect: fond.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 22, cornerHeight: 22, transform: nil))
        ctx.setStrokeColor(clair ? CGColor(gray: 0, alpha: 0.1) : CGColor(gray: 1, alpha: 0.4))
        ctx.setLineWidth(1)
        ctx.strokePath()
        let apps = (apps ?? []).map { NSWorkspace.shared.icon(forFile: $0) }
        let telechargements = NSWorkspace.shared.icon(forFile: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads").path)
        var icones: [NSImage?] = [Heros.finder()] + apps + [nil, telechargements]
        if scene.phase != .perdu { icones.append(Heros.corbeille(pleine: false)) }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (rang, icone) in icones.enumerated() {
            let cx = scene.dockMin + (CGFloat(rang) + 0.5) * pas
            guard let icone else {
                ctx.setFillColor(clair ? CGColor(gray: 0, alpha: 0.2) : CGColor(gray: 1, alpha: 0.45))
                ctx.fill(CGRect(x: cx - 0.5, y: fond.minY + 10, width: 1, height: fond.height - 20))
                continue
            }
            icone.draw(in: NSRect(x: cx - t / 2, y: fond.minY + 7, width: t, height: t))
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Ce que l'écran ne montre pas : l'encoche (du matériel, noire) et les coins arrondis du haut de l'écran.
    private static func materiel(_ ctx: CGContext) {
        let n = encoche, r: CGFloat = 9
        let p = CGMutablePath()
        p.move(to: CGPoint(x: n.minX - 6, y: n.maxY))
        p.addQuadCurve(to: CGPoint(x: n.minX, y: n.maxY - 6), control: CGPoint(x: n.minX, y: n.maxY))
        p.addLine(to: CGPoint(x: n.minX, y: n.minY + r))
        p.addQuadCurve(to: CGPoint(x: n.minX + r, y: n.minY), control: CGPoint(x: n.minX, y: n.minY))
        p.addLine(to: CGPoint(x: n.maxX - r, y: n.minY))
        p.addQuadCurve(to: CGPoint(x: n.maxX, y: n.minY + r), control: CGPoint(x: n.maxX, y: n.minY))
        p.addLine(to: CGPoint(x: n.maxX, y: n.maxY - 6))
        p.addQuadCurve(to: CGPoint(x: n.maxX + 6, y: n.maxY), control: CGPoint(x: n.maxX, y: n.maxY))
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fillPath()
        // les coins du haut de l'écran
        let c: CGFloat = 10, H = taille.height, W = taille.width
        for (x, sens) in [(CGFloat(0), CGFloat(1)), (W, -1)] {
            let q = CGMutablePath()
            q.move(to: CGPoint(x: x, y: H))
            q.addLine(to: CGPoint(x: x, y: H - c))
            q.addQuadCurve(to: CGPoint(x: x + sens * c, y: H), control: CGPoint(x: x, y: H))
            q.closeSubpath()
            ctx.addPath(q)
        }
        ctx.fillPath()
    }
}
