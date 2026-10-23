import AppKit
import SpriteKit

/// Le héros, fait de TON Mac (Erwan, 23/10 : « le personnage se construit avec la tête de l'app Finder, et on voit ce
/// qu'il a comme corps ») : la tête, c'est l'icône du Finder (tous les Mac l'ont) ; le corps, ce sont les premières
/// apps de ton Dock (le torse, deux bras, deux jambes). Chaque Mac a son héros.
/// Ses vies se voient sur lui : chaque coup lui fait perdre un membre, qui tombe ; une app du Dock ramassée peut lui en
/// rendre un ; sans membres, le coup suivant emporte la tête. Il peut se baisser (↓) pour laisser passer ce qui vole
/// à hauteur de tête.
final class Heros {
    enum Partie: Int, CaseIterable { case tete, torse, brasG, brasD, jambeG, jambeD }

    let racine = SKNode()
    private(set) var morceaux: [Partie: SKSpriteNode] = [:]
    /// Les membres encore là (l'ordre où il les perd : un bras, l'autre, une jambe, l'autre, puis le torse).
    private(set) var restants: [Partie] = [.brasD, .brasG, .jambeD, .jambeG, .torse]
    private var textures: [Partie: SKTexture] = [:]
    let tailles: [Partie: CGFloat]
    /// Debout, ses pieds sont à l'origine de `racine`.
    let hauteur: CGFloat

    init(echelle s: CGFloat) {
        tailles = [.tete: 50 * s, .torse: 40 * s, .brasG: 25 * s, .brasD: 25 * s, .jambeG: 27 * s, .jambeD: 27 * s]
        hauteur = (27 * 0.85 + 40 * 0.78 + 50 * 0.92) * s
        let icones = Heros.iconesDuDock()
        for p in Partie.allCases {
            let image = p == .tete ? Heros.finder() : icones[(p.rawValue - 1) % max(1, icones.count)].1
            textures[p] = SKTexture(cgImage: Heros.image(image, tailles[p]! * 2))
            ajouter(p)
        }
        poser(marche: 0, enLAir: false, accroupi: 0)
    }

    private func ajouter(_ p: Partie) {
        let t = tailles[p]!
        let n = SKSpriteNode(texture: textures[p], size: CGSize(width: t, height: t))
        n.zPosition = p == .tete ? 3 : (p == .torse ? 2 : (p == .brasG || p == .jambeG ? 1 : 4))
        racine.addChild(n)
        morceaux[p] = n
    }

    /// Où va chaque morceau, relatif aux pieds : les jambes et les bras se balancent quand il marche ; accroupi (0 → 1),
    /// les jambes se plient et tout le haut descend.
    func place(_ p: Partie, marche m: CGFloat, enLAir: Bool, accroupi a: CGFloat = 0) -> (CGPoint, CGFloat) {
        let tJ = tailles[.jambeG]!, tT = tailles[.torse]!, tTe = tailles[.tete]!
        let baisse = a * (tJ * 0.55 + tT * 0.35)
        let hanches = tJ * 0.85 - a * tJ * 0.45
        let epaules = hanches + tT * 0.78 - a * tT * 0.35
        let pas = enLAir ? 0.5 : sin(m) * (1 - a)
        switch p {
        case .jambeG: return (CGPoint(x: -tT * (0.2 + 0.25 * a) + pas * tJ * 0.15, y: tJ * (0.45 - 0.15 * a)), -pas * 0.35 + a * 0.9)
        case .jambeD: return (CGPoint(x: tT * (0.2 + 0.25 * a) - pas * tJ * 0.15, y: tJ * (0.45 - 0.15 * a)), pas * 0.35 - a * 0.9)
        case .torse: return (CGPoint(x: 0, y: hanches + tT * 0.42 + abs(pas) * 2), 0)
        case .brasG: return (CGPoint(x: -tT * 0.62, y: epaules - tailles[.brasG]! * 0.2), enLAir ? 0.9 : pas * 0.5 + a * 0.6)
        case .brasD: return (CGPoint(x: tT * 0.62, y: epaules - tailles[.brasD]! * 0.2), enLAir ? -0.9 : -pas * 0.5 - a * 0.6)
        case .tete: return (CGPoint(x: 0, y: epaules + tTe * 0.42 + abs(pas) * 2 - baisse * 0.1), pas * 0.06)
        }
    }

    func poser(marche m: CGFloat, enLAir: Bool, accroupi a: CGFloat) {
        for (p, n) in morceaux where n.parent === racine {
            let (pos, angle) = place(p, marche: m, enLAir: enLAir, accroupi: a)
            n.position = pos
            n.zRotation = angle
        }
    }

    /// Le haut de sa tête (d'où partent ses tirs), relatif aux pieds.
    func sommet(accroupi a: CGFloat) -> CGFloat { place(.tete, marche: 0, enLAir: false, accroupi: a).0.y + tailles[.tete]! * 0.5 }

    /// Un coup : il perd le prochain membre (rendu pour qu'on le fasse tomber) ; nil = il n'en avait plus (la tête).
    func perdre() -> (Partie, SKSpriteNode)? {
        guard !restants.isEmpty else { return nil }
        let p = restants.removeFirst()
        guard let n = morceaux[p] else { return nil }
        morceaux[p] = nil
        return (p, n)
    }

    /// Une app du Dock ramassée : il retrouve le dernier membre perdu.
    @discardableResult
    func reparer() -> Partie? {
        let ordre: [Partie] = [.brasD, .brasG, .jambeD, .jambeG, .torse]
        guard let p = ordre.reversed().first(where: { morceaux[$0] == nil }) else { return nil }
        ajouter(p)
        restants.insert(p, at: 0)
        restants.sort { ordre.firstIndex(of: $0)! < ordre.firstIndex(of: $1)! }
        return p
    }

    var manque: Bool { restants.count < 5 }

    /// La tête rougit quand le canon chauffe (0 → 1).
    func chauffer(_ c: CGFloat) {
        guard let t = morceaux[.tete] else { return }
        t.color = NSColor(srgbRed: 1, green: 0.25, blue: 0.2, alpha: 1)
        t.colorBlendFactor = c * 0.7
    }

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
