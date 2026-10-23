import SpriteKit

/// Les rejetons du monstre, à la Space Invaders (Erwan, 23/10) : une escouade de petits monstres en pixel art qu'elle
/// relâche de sa gueule. Ils se rangent en formation, avancent de gauche à droite, descendent d'un cran à chaque bord,
/// et vont de plus en plus vite à mesure qu'il en reste peu. Abattu, un rejeton rend ses pixels au fond d'écran.
final class Formation {
    final class Rejeton {
        let noeud: SKSpriteNode
        let colonne: Int
        let rang: Int
        var vivant = true
        /// Il sort de la gueule et file à sa place (0 → 1).
        var sortie: Double
        let depart: CGPoint
        init(_ n: SKSpriteNode, _ c: Int, _ r: Int, retard: Double, depart: CGPoint) {
            noeud = n; colonne = c; rang = r; sortie = -retard; self.depart = depart
        }
    }

    private(set) var membres: [Rejeton] = []
    private let colonnes: Int
    private let rangs: Int
    private let ecartX: CGFloat
    private let ecartY: CGFloat
    /// Le centre du rejeton en haut à gauche.
    private var origine: CGPoint
    private var sens: CGFloat = 1
    /// Leur vitesse de côté (pour viser en avance).
    private(set) var vitesseX: CGFloat = 0
    private var image = 0
    private var avantPas: Double = 0
    private let textures: [SKTexture]
    let taille: CGSize

    init(dans scene: SKScene, depuis gueule: CGPoint, colonnes: Int, rangs: Int, haut: CGFloat, k: CGFloat) {
        self.colonnes = colonnes
        self.rangs = rangs
        let pixel = 4 * min(1.8, k)
        textures = Formation.motifs.map { Formation.texture($0, pixel: pixel) }
        taille = CGSize(width: CGFloat(Formation.motifs[0][0].count) * pixel, height: CGFloat(Formation.motifs[0].count) * pixel)
        ecartX = taille.width * 1.7
        ecartY = taille.height * 1.6
        origine = CGPoint(x: gueule.x - CGFloat(colonnes - 1) * ecartX / 2, y: haut)
        for r in 0..<rangs {
            for c in 0..<colonnes {
                let n = SKSpriteNode(texture: textures[0], size: taille)
                n.position = gueule
                n.setScale(0.2)
                n.zPosition = 22
                scene.addChild(n)
                membres.append(Rejeton(n, c, r, retard: Double(r * colonnes + c) * 0.035, depart: gueule))
            }
        }
    }

    var vivants: Int { membres.filter(\.vivant).count }
    var total: Int { membres.count }
    var enPlace: Bool { membres.allSatisfy { $0.sortie >= 1 } }

    func place(_ m: Rejeton) -> CGPoint {
        CGPoint(x: origine.x + CGFloat(m.colonne) * ecartX, y: origine.y - CGFloat(m.rang) * ecartY)
    }

    /// Fait avancer la formation ; vrai si elle a atteint le bas (`sol`).
    func avancer(_ dt: Double, vitesse: CGFloat, largeur: CGFloat, sol: CGFloat) -> Bool {
        for m in membres where m.sortie < 1 {
            m.sortie = min(1, m.sortie + dt / 0.6)
            let u = CGFloat(max(0, m.sortie))
            let e = 1 - pow(1 - u, 3)
            let p = place(m)
            m.noeud.position = CGPoint(x: m.depart.x + (p.x - m.depart.x) * e, y: m.depart.y + (p.y - m.depart.y) * e)
            m.noeud.setScale(0.2 + 0.8 * e)
        }
        guard enPlace else { return false }
        let vivantsListe = membres.filter(\.vivant)
        guard let gauche = vivantsListe.map({ place($0).x }).min(), let droite = vivantsListe.map({ place($0).x }).max()
        else { return false }
        // plus ils sont rares, plus ils vont vite
        let rarete = 1 + 2.6 * (1 - CGFloat(vivantsListe.count) / CGFloat(max(1, total)))
        vitesseX = sens * vitesse * rarete
        origine.x += vitesseX * CGFloat(dt)
        let marge = taille.width
        if (sens > 0 && droite + taille.width / 2 > largeur - marge) || (sens < 0 && gauche - taille.width / 2 < marge) {
            sens = -sens
            origine.y -= ecartY * 0.55
        }
        // leurs pattes : deux images, au rythme de leur marche
        avantPas -= dt * Double(rarete)
        if avantPas <= 0 {
            avantPas = 0.35
            image = 1 - image
        }
        for m in vivantsListe {
            m.noeud.texture = textures[image]
            m.noeud.position = place(m)
        }
        let bas = vivantsListe.map { place($0).y }.min() ?? .greatestFiniteMagnitude
        return bas - taille.height / 2 < sol
    }

    /// Le rejeton touché par ce point, s'il y en a un.
    func touche(_ p: CGPoint) -> Rejeton? {
        membres.first { m in
            m.vivant && m.sortie >= 1 &&
                abs(m.noeud.position.x - p.x) < taille.width / 2 && abs(m.noeud.position.y - p.y) < taille.height / 2
        }
    }

    /// Un tireur au hasard : le plus bas de sa colonne (comme dans Space Invaders).
    func tireur() -> Rejeton? {
        guard enPlace else { return nil }
        let parColonne = Dictionary(grouping: membres.filter(\.vivant), by: \.colonne)
        return parColonne.values.compactMap { $0.max(by: { $0.rang < $1.rang }) }.randomElement()
    }

    func tuer(_ m: Rejeton) {
        m.vivant = false
        m.noeud.removeFromParent()
    }

    func vider() {
        for m in membres { m.noeud.removeFromParent() }
        membres = []
    }

    // MARK: Le dessin

    /// Deux images : X noir, o œil blanc ; ses pattes changent d'une image à l'autre.
    private static let motifs: [[String]] = [
        ["...XXXXX...",
         ".XXXXXXXXX.",
         "XXXXXXXXXXX",
         "XXoXXXXXoXX",
         "XXXXXXXXXXX",
         "XXX.XXX.XXX",
         ".X.X...X.X.",
         "X.........X"],
        ["...XXXXX...",
         ".XXXXXXXXX.",
         "XXXXXXXXXXX",
         "XXoXXXXXoXX",
         "XXXXXXXXXXX",
         "XXX.XXX.XXX",
         "..X.X.X.X..",
         ".X.......X."],
    ]

    /// Un rejeton noir cerné de blanc (lisible sur le fond comme sur le vide), aux yeux blancs.
    private static func texture(_ motif: [String], pixel: CGFloat) -> SKTexture {
        let echelle: CGFloat = 2
        let c = pixel * echelle
        let lignes = motif.count, cols = motif[0].count
        let bord = c * 0.5
        let w = Int(CGFloat(cols) * c + 2 * bord), h = Int(CGFloat(lignes) * c + 2 * bord)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        func case_(_ r: Int, _ col: Int) -> CGRect {
            CGRect(x: bord + CGFloat(col) * c, y: CGFloat(h) - bord - CGFloat(r + 1) * c, width: c, height: c)
        }
        // le contour blanc, puis le corps noir, puis les yeux
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        for (r, l) in motif.enumerated() { for (col, ch) in l.enumerated() where ch != "." { ctx.fill(case_(r, col).insetBy(dx: -bord, dy: -bord)) } }
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        for (r, l) in motif.enumerated() { for (col, ch) in l.enumerated() where ch != "." { ctx.fill(case_(r, col)) } }
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        for (r, l) in motif.enumerated() { for (col, ch) in l.enumerated() where ch == "o" { ctx.fill(case_(r, col)) } }
        let t = SKTexture(cgImage: ctx.makeImage()!)
        t.filteringMode = .nearest
        return t
    }
}
