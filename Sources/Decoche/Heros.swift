import AppKit
import SpriteKit

/// Le héros, fait de TON Mac (Erwan, 23/10 : « le personnage se construit avec la tête de l'app Finder, et on voit ce
/// qu'il a comme corps ») : la tête, c'est l'icône du Finder (tous les Mac l'ont) ; le corps, ce sont les premières
/// apps de ton Dock (le torse, deux bras, deux jambes). Chaque Mac a son héros.
/// Ses vies se voient sur lui : chaque coup lui fait perdre un membre, qui tombe sur le Dock (on peut aller le
/// rechercher) ; sans membres, le coup suivant emporte la tête. Sans jambes, il se tasse sur le Dock (Erwan).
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

    /// L'ordre où il perd ses membres : un bras, l'autre, une jambe, l'autre, puis le torse.
    static let ordre: [Partie] = [.brasD, .brasG, .jambeD, .jambeG, .torse]
    /// 0 debout, 1 tassé sur le Dock (il n'a plus de jambes).
    private var affaisse: CGFloat = 0
    /// La place vide d'un membre qu'on peut encore aller rechercher : une silhouette en pointillés qui pulse (Erwan :
    /// « on ne distingue pas que l'on peut récupérer un membre »).
    private var fantomes: [Partie: SKShapeNode] = [:]
    private var pouls: CGFloat = 0

    init(echelle s: CGFloat) {
        tailles = [.tete: 50 * s, .torse: 40 * s, .brasG: 25 * s, .brasD: 25 * s, .jambeG: 27 * s, .jambeD: 27 * s]
        hauteur = (27 * 0.85 + 40 * 0.78 + 50 * 0.92) * s
        let icones = Heros.iconesDuDock()
        for p in Partie.allCases {
            let image = p == .tete ? Heros.finder() : icones[(p.rawValue - 1) % max(1, icones.count)].1
            textures[p] = SKTexture(cgImage: Heros.image(image, tailles[p]! * 2))
            ajouter(p)
        }
        poser(marche: 0, enLAir: false)
    }

    private func ajouter(_ p: Partie) {
        let t = tailles[p]!
        let n = SKSpriteNode(texture: textures[p], size: CGSize(width: t, height: t))
        n.zPosition = p == .tete ? 3 : (p == .torse ? 2 : (p == .brasG || p == .jambeG ? 1 : 4))
        racine.addChild(n)
        morceaux[p] = n
    }

    var sansJambes: Bool { morceaux[.jambeG] == nil && morceaux[.jambeD] == nil }

    /// Où va chaque morceau, relatif aux pieds : les jambes et les bras se balancent quand il marche ; sans jambes, le
    /// torse se pose sur le Dock ; sans torse, la tête aussi.
    func place(_ p: Partie, marche m: CGFloat, enLAir: Bool) -> (CGPoint, CGFloat) {
        let tJ = tailles[.jambeG]!, tT = tailles[.torse]!, tTe = tailles[.tete]!
        let a = affaisse
        let hanches = tJ * 0.85 * (1 - a) + tT * 0.08 * a
        let epaules = hanches + tT * 0.78
        let pas = enLAir ? 0.5 : sin(m) * (1 - a)
        // tassé, il avance en se dandinant
        let dandine = sin(m) * 0.12 * a
        switch p {
        case .jambeG: return (CGPoint(x: -tT * 0.2 + pas * tJ * 0.15, y: tJ * 0.45), -pas * 0.35)
        case .jambeD: return (CGPoint(x: tT * 0.2 - pas * tJ * 0.15, y: tJ * 0.45), pas * 0.35)
        case .torse: return (CGPoint(x: 0, y: hanches + tT * 0.42 + abs(pas) * 2), dandine)
        case .brasG: return (CGPoint(x: -tT * 0.62, y: epaules - tailles[.brasG]! * 0.2), enLAir ? 0.9 : pas * 0.5 + dandine)
        case .brasD: return (CGPoint(x: tT * 0.62, y: epaules - tailles[.brasD]! * 0.2), enLAir ? -0.9 : -pas * 0.5 + dandine)
        case .tete:
            if morceaux[.torse] == nil { return (CGPoint(x: 0, y: tTe * 0.5), sin(m) * 0.1) }
            return (CGPoint(x: 0, y: epaules + tTe * 0.42 + abs(pas) * 2), pas * 0.06 + dandine * 0.5)
        }
    }

    func poser(marche m: CGFloat, enLAir: Bool) {
        affaisse += ((sansJambes ? 1 : 0) - affaisse) * 0.2
        for (p, n) in morceaux where n.parent === racine {
            let (pos, angle) = place(p, marche: m, enLAir: enLAir)
            n.position = pos
            n.zRotation = angle
        }
        pouls += 0.13
        for (p, f) in fantomes {
            let (pos, angle) = place(p, marche: m, enLAir: enLAir)
            f.position = pos
            f.zRotation = angle
            f.alpha = 0.45 + 0.4 * sin(pouls)
        }
    }

    /// La place vide de ce membre, dans le repère de `ici` (le fil qui la relie au membre tombé), s'il en a une.
    func placeVide(_ p: Partie, dans ici: SKNode) -> CGPoint? {
        guard let f = fantomes[p] else { return nil }
        return racine.convert(f.position, to: ici)
    }

    /// Montre (ou retire) la place vide de ce membre.
    func fantome(_ p: Partie, _ visible: Bool) {
        if visible, fantomes[p] == nil, morceaux[p] == nil {
            let t = tailles[p]!
            let forme = CGPath(roundedRect: CGRect(x: -t / 2, y: -t / 2, width: t, height: t), cornerWidth: t * 0.24, cornerHeight: t * 0.24,
                               transform: nil)
            let f = SKShapeNode(path: forme.copy(dashingWithPhase: 0, lengths: [t * 0.13, t * 0.09]))
            f.strokeColor = .white
            f.lineWidth = max(1.5, t * 0.06)
            f.lineCap = .round
            f.zPosition = 0.5
            racine.addChild(f)
            fantomes[p] = f
        } else if !visible {
            fantomes[p]?.removeFromParent()
            fantomes[p] = nil
        }
    }

    /// Le haut de sa tête, relatif aux pieds : sa taille du moment.
    var taille: CGFloat { place(.tete, marche: 0, enLAir: false).0.y + tailles[.tete]! * 0.5 }

    /// Un coup : il perd le prochain membre (rendu pour qu'on le fasse tomber) ; nil = il n'en avait plus (la tête).
    func perdre() -> (Partie, SKSpriteNode)? {
        guard !restants.isEmpty else { return nil }
        let p = restants.removeFirst()
        guard let n = morceaux[p] else { return nil }
        morceaux[p] = nil
        return (p, n)
    }

    /// Il récupère ce membre (ramassé sur le Dock) ; faux s'il l'avait déjà.
    @discardableResult
    func remettre(_ p: Partie) -> Bool {
        guard p != .tete, morceaux[p] == nil else { return false }
        fantome(p, false)
        ajouter(p)
        restants.append(p)
        restants.sort { Heros.ordre.firstIndex(of: $0)! < Heros.ordre.firstIndex(of: $1)! }
        return true
    }

    /// Un membre de rechange (un bonus) : le dernier perdu.
    @discardableResult
    func reparer() -> Partie? {
        guard let p = Heros.ordre.reversed().first(where: { morceaux[$0] == nil }) else { return nil }
        remettre(p)
        return p
    }

    var manque: Bool { restants.count < 5 }

    // MARK: Les icônes

    /// Les apps du Dock, dans l'ordre (sans le Finder) ; à défaut, quelques apps du système ; celles d'Apple en vitrine.
    static func iconesDuDock() -> [(String, NSImage)] {
        if let apps = Vitrine.apps {
            return apps.map { (URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent, NSWorkspace.shared.icon(forFile: $0)) }
        }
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

    /// La Corbeille telle que le Dock la dessine (ses images, dans Dock.app), vide ou pleine, en sombre si le style des
    /// icônes du système est « Sombre ». NSImage.trashEmptyName suit l'apparence de l'app (sombre en mode sombre) : ce
    /// n'était pas celle du Dock, et à la défaite on voyait une deuxième Corbeille se soulever (24/10).
    static func corbeille(pleine: Bool) -> NSImage {
        let style = UserDefaults.standard.string(forKey: "AppleIconAppearanceTheme") ?? ""
        let nom = "s-trash\(pleine ? "full" : "empty")\(style.contains("Dark") ? "2" : "")@2x.png"
        return NSImage(contentsOfFile: "/System/Library/CoreServices/Dock.app/Contents/Resources/" + nom)
            ?? NSImage(named: pleine ? NSImage.trashFullName : NSImage.trashEmptyName) ?? NSImage(size: NSSize(width: 64, height: 64))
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
