import AppKit
import AVFoundation

/// Le vrai bureau du Mac : l'écran, son encoche (ou celle qu'on lui fabrique), le haut du Dock, et, pour les captures,
/// l'image exacte du fond d'écran (celle que le système affiche, même un Aerial).
struct Bureau {
    let ecran: NSScreen
    /// En points, origine en bas à gauche de l'écran (comme SpriteKit).
    let taille: CGSize
    /// L'encoche, dans ces coordonnées ; `vraie` = l'encoche matérielle d'un MacBook.
    let encoche: CGRect
    let vraie: Bool
    /// Le haut du Dock (0 s'il est masqué ou sur le côté) et la hauteur de la barre des menus.
    let hautDock: CGFloat
    let barreMenus: CGFloat
    /// Le fond d'écran, à la taille de l'écran en pixels, cadré comme macOS (« Remplir l'écran ») ; seulement pour les
    /// captures : en jeu, le vrai bureau est sous la fenêtre transparente, une image d'un pixel suffit.
    let fond: CGImage

    /// `avecFond` : lire le fond d'écran (les captures). Le jeu ne le lit pas (24/10) : c'était du travail pour rien au
    /// lancement (une image extraite d'une vidéo Aerial), et une lecture que le bac à sable de l'App Store refuserait.
    static func charger(_ ecran: NSScreen, avecFond: Bool) -> Bureau {
        let f = ecran.frame
        let v = ecran.visibleFrame
        let barre = max(24, f.maxY - v.maxY)
        var encoche: CGRect
        var vraie = false
        if let g = ecran.auxiliaryTopLeftArea, let d = ecran.auxiliaryTopRightArea, ecran.safeAreaInsets.top > 0 {
            // l'encoche du MacBook : entre les deux zones de la barre des menus
            let h = ecran.safeAreaInsets.top
            encoche = CGRect(x: g.maxX - f.minX, y: f.height - h, width: d.minX - g.maxX, height: h)
            vraie = true
        } else {
            // pas d'encoche (écran externe, iMac…) : le monstre s'en fabrique une, au milieu, de la taille de celle
            // d'un MacBook (Erwan, 23/10 : « pour ceux qui n'ont pas d'encoche, en créer une artificiellement »)
            let l: CGFloat = 196
            encoche = CGRect(x: f.width / 2 - l / 2, y: f.height - barre, width: l, height: barre)
        }
        let dock = v.minY - f.minY
        let pixels = CGSize(width: f.width * ecran.backingScaleFactor, height: f.height * ecran.backingScaleFactor)
        let image = avecFond ? Bureau.imageDuFond(ecran).flatMap { Bureau.remplir($0, pixels) } ?? Bureau.fondDeSecours(pixels)
            : Bureau.fondDeSecours(CGSize(width: 1, height: 1))
        return Bureau(ecran: ecran, taille: f.size, encoche: encoche, vraie: vraie, hautDock: dock, barreMenus: barre,
                      fond: image)
    }

    // MARK: Le fond d'écran

    /// Le choix de cet écran dans les réglages du système (com.apple.wallpaper), sinon ce que NSWorkspace en dit.
    static func imageDuFond(_ ecran: NSScreen) -> CGImage? {
        if let c = choixDuSysteme(ecran) { return c }
        if let u = NSWorkspace.shared.desktopImageURL(for: ecran) { return imageFichier(u) }
        return nil
    }

    private static func choixDuSysteme(_ ecran: NSScreen) -> CGImage? {
        let reglages = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
        guard let data = try? Data(contentsOf: reglages),
              let racine = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        var entree = (racine["Displays"] as? [String: Any])?[uuid(ecran)] as? [String: Any]
        if entree?["Desktop"] == nil { entree = racine["AllSpacesAndDisplays"] as? [String: Any] }
        guard let bureau = entree?["Desktop"] as? [String: Any],
              let contenu = bureau["Content"] as? [String: Any],
              let choix = (contenu["Choices"] as? [[String: Any]])?.first else { return nil }
        let fournisseur = choix["Provider"] as? String ?? ""
        let config = (choix["Configuration"] as? Data).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
        if fournisseur.hasSuffix("aerials"), let id = config?["assetID"] as? String {
            // un Aerial : la vidéo est dans le dossier des fonds ; on prend une image de son début
            let video = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/com.apple.wallpaper/aerials/videos/\(id).mov")
            return imageVideo(video)
        }
        if let rel = (config?["url"] as? [String: Any])?["relative"] as? String, let u = URL(string: rel) {
            return imageFichier(u)
        }
        return nil
    }

    private static func uuid(_ ecran: NSScreen) -> String {
        guard let n = ecran.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let u = CGDisplayCreateUUIDFromDisplayID(n)?.takeRetainedValue() else { return "" }
        return CFUUIDCreateString(nil, u) as String
    }

    static func imageFichier(_ u: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    private static func imageVideo(_ u: URL) -> CGImage? {
        guard FileManager.default.fileExists(atPath: u.path) else { return nil }
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: u))
        g.appliesPreferredTrackTransform = true
        g.requestedTimeToleranceBefore = .zero
        g.requestedTimeToleranceAfter = .zero
        return try? g.copyCGImage(at: CMTime(seconds: 1, preferredTimescale: 600), actualTime: nil)
    }

    /// Cadrée comme macOS : l'image remplit l'écran, centrée, quitte à déborder.
    static func remplir(_ image: CGImage, _ pixels: CGSize) -> CGImage? {
        let w = Int(pixels.width), h = Int(pixels.height)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
        let iw = CGFloat(image.width), ih = CGFloat(image.height)
        let k = max(pixels.width / iw, pixels.height / ih)
        let r = CGRect(x: (pixels.width - iw * k) / 2, y: (pixels.height - ih * k) / 2, width: iw * k, height: ih * k)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: r)
        return ctx.makeImage()
    }

    private static func fondDeSecours(_ pixels: CGSize) -> CGImage {
        let w = Int(pixels.width), h = Int(pixels.height)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        let couleurs = [CGColor(red: 0.16, green: 0.22, blue: 0.45, alpha: 1), CGColor(red: 0.85, green: 0.45, blue: 0.4, alpha: 1)]
        let degrade = CGGradient(colorsSpace: nil, colors: couleurs as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(degrade, start: .zero, end: CGPoint(x: 0, y: h), options: [])
        return ctx.makeImage()!
    }
}
