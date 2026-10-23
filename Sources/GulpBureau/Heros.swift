import AppKit
import SpriteKit

/// Le héros, fait de TON Mac (Erwan, 23/10 : « le personnage se construit avec la tête de l'app Finder, et on voit ce
/// qu'il a comme corps ») : la tête, c'est l'icône du Finder (tous les Mac l'ont) ; le corps, ce sont les premières
/// apps de ton Dock (le torse, deux bras, deux jambes). Chaque Mac a son héros.
/// Ses vies se voient sur lui : chaque coup lui fait perdre un membre, qui tombe ; sans membres, le coup suivant
/// emporte la tête.
final class Heros {
    enum Partie: Int, CaseIterable { case tete, torse, brasG, brasD, jambeG, jambeD }

    let racine = SKNode()
    private(set) var morceaux: [Partie: SKSpriteNode] = [:]
    /// Les membres encore là (l'ordre où il les perd : un bras, l'autre, une jambe, l'autre, puis le torse).
    private(set) var restants: [Partie] = [.brasD, .brasG, .jambeD, .jambeG, .torse]
    let tailles: [Partie: CGFloat]
    /// Ses pieds sont à l'origine de `racine` ; sa hauteur debout.
    let hauteur: CGFloat
    private(set) var noms: [Partie: String] = [:]

    init(echelle s: CGFloat) {
        tailles = [.tete: 50 * s, .torse: 40 * s, .brasG: 25 * s, .brasD: 25 * s, .jambeG: 27 * s, .jambeD: 27 * s]
        hauteur = (27 + 40 * 0.92 + 50 * 0.9) * s
        let icones = Heros.iconesDuDock()
        for p in Partie.allCases {
            let (nom, image) = p == .tete ? ("Finder", Heros.finder()) : icones[(p.rawValue - 1) % max(1, icones.count)]
            let t = tailles[p]!
            let n = SKSpriteNode(texture: SKTexture(cgImage: Heros.image(image, t * 2)), size: CGSize(width: t, height: t))
            n.zPosition = p == .tete ? 3 : (p == .torse ? 2 : (p == .brasG || p == .jambeG ? 1 : 4))
            racine.addChild(n)
            morceaux[p] = n
            noms[p] = nom
        }
        poser(marche: 0, enLAir: false)
    }

    /// Où va chaque morceau, relatif aux pieds : les jambes et les bras se balancent quand il marche.
    func place(_ p: Partie, marche m: CGFloat, enLAir: Bool) -> (CGPoint, CGFloat) {
        let tJ = tailles[.jambeG]!, tT = tailles[.torse]!, tTe = tailles[.tete]!
        let hanches = tJ * 0.85
        let epaules = hanches + tT * 0.78
        let pas = enLAir ? 0.5 : sin(m)
        switch p {
        case .jambeG: return (CGPoint(x: -tT * 0.2 + pas * tJ * 0.15, y: tJ * 0.45), -pas * 0.35)
        case .jambeD: return (CGPoint(x: tT * 0.2 - pas * tJ * 0.15, y: tJ * 0.45), pas * 0.35)
        case .torse: return (CGPoint(x: 0, y: hanches + tT * 0.42 + abs(pas) * 2), 0)
        case .brasG: return (CGPoint(x: -tT * 0.62, y: epaules - tailles[.brasG]! * 0.2), (enLAir ? 0.9 : pas * 0.5))
        case .brasD: return (CGPoint(x: tT * 0.62, y: epaules - tailles[.brasD]! * 0.2), (enLAir ? -0.9 : -pas * 0.5))
        case .tete: return (CGPoint(x: 0, y: epaules + tTe * 0.42 + abs(pas) * 2), pas * 0.06)
        }
    }

    func poser(marche m: CGFloat, enLAir: Bool) {
        for (p, n) in morceaux where n.parent === racine {
            let (pos, a) = place(p, marche: m, enLAir: enLAir)
            n.position = pos
            n.zRotation = a
        }
    }

    /// Le haut de sa tête (d'où partent ses tirs), relatif aux pieds.
    var sommet: CGFloat { place(.tete, marche: 0, enLAir: false).0.y + tailles[.tete]! * 0.5 }

    /// Un coup : il perd le prochain membre (rendu pour qu'on le fasse tomber) ; nil = il n'en avait plus (la tête).
    func perdre() -> (Partie, SKSpriteNode)? {
        guard !restants.isEmpty else { return nil }
        let p = restants.removeFirst()
        guard let n = morceaux[p] else { return nil }
        return (p, n)
    }

    var entier: Bool { restants.count == 5 }

    // MARK: Les icônes

    /// Les apps du Dock, dans l'ordre (sans le Finder) ; à défaut, quelques apps du système.
    static func iconesDuDock() -> [(String, NSImage)] {
        let d = UserDefaults(suiteName: "com.apple.dock")
        let apps = (d?.array(forKey: "persistent-apps") as? [[String: Any]]) ?? []
        var res: [(String, NSImage)] = []
        for a in apps {
            guard let td = a["tile-data"] as? [String: Any],
                  let fd = td["file-data"] as? [String: Any],
                  let s = fd["_CFURLString"] as? String, let u = URL(string: s) else { continue }
            res.append((td["file-label"] as? String ?? u.deletingPathExtension().lastPathComponent,
                        NSWorkspace.shared.icon(forFile: u.path)))
        }
        if res.count < 5 {
            for chemin in ["/System/Applications/Safari.app", "/System/Applications/Mail.app", "/System/Applications/Music.app",
                           "/System/Applications/Photos.app", "/System/Applications/Notes.app"] {
                res.append((URL(fileURLWithPath: chemin).deletingPathExtension().lastPathComponent,
                            NSWorkspace.shared.icon(forFile: chemin)))
            }
        }
        return res
    }

    static func finder() -> NSImage {
        NSWorkspace.shared.icon(forFile: "/System/Library/CoreServices/Finder.app")
    }

    static func image(_ i: NSImage, _ pixels: CGFloat) -> CGImage {
        var r = CGRect(x: 0, y: 0, width: pixels, height: pixels)
        if let c = i.cgImage(forProposedRect: &r, context: nil, hints: nil) { return c }
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(pixels), pixelsHigh: Int(pixels), bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        i.draw(in: r)
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage!
    }
}
