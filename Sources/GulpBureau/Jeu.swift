import AppKit
import SpriteKit

/// « Grimpe à l'encoche » (23/10, choix d'Erwan après « trop copié sur Space Invaders »).
///
/// L'encoche fuit : elle laisse tomber des gouttes de noir qui brûlent ton fond d'écran. Bouchon, un petit bouchon de
/// liège à pattes, part du Dock pour aller la boucher. Il marche tout seul (façon Lemmings) : il saute sur ce qu'il
/// peut atteindre, fait demi-tour devant un mur ou un vide trop grand. Le terrain, ce sont TES fenêtres : tu les
/// déplaces à la souris pour lui bâtir un chemin ; s'il est debout sur une fenêtre, tu l'emportes avec (trop brusque,
/// il tombe). Tes fenêtres sont aussi tes parapluies : une goutte sur Bouchon le fait chuter, une goutte sur le bureau
/// nu brûle le fond. Bouchon dans l'encoche : la fuite s'arrête, il ressort d'un « pop », la manche suivante fuit plus
/// fort. La moitié du fond brûlée : elle aspire le reste. L'encoche ne grossit jamais (Erwan).
final class SceneJeu: SKScene {
    enum Phase { case arrivee, route, bouche, perdu }

    let bureau: Bureau
    let papier: ScenePapier
    var touches: Set<UInt16> = []
    /// Capture : des fenêtres inventées à la place des vraies (un escalier jusqu'à l'encoche).
    var fenetresFictives: [Fenetre]?
    var enPause = false
    /// Le panneau d'infos (score, record) : il est dans une fenêtre à part, cliquable.
    var surInfos: ((String) -> Void)?
    private(set) var phase = Phase.arrivee
    private var temps: Double = 0
    private var dernier: TimeInterval = 0
    private let k: CGFloat
    private let ks: CGFloat

    // MARK: Le terrain
    private var fenetres: [Fenetre] = []
    private var avantLecture: Double = 0
    private static let sol = -1

    // MARK: Bouchon
    private let perso = SKSpriteNode()
    private let textures: [SKTexture]
    private let taillePerso: CGSize
    /// Ses pieds (milieu bas).
    private var p = CGPoint.zero
    private var v = CGVector.zero
    private var sens: CGFloat = 1
    private var auSol = false
    private var support: Int?
    private var etourdi: Double = 0
    private var marche: Double = 0
    private var depart = 0

    // MARK: L'encoche
    private let encoche = SKShapeNode()
    private let liege = SKShapeNode()
    private var apparition: CGFloat
    private var bouchee: Double = 0
    private var manche = 1
    private var bouchons = 0
    private var record = UserDefaults.standard.integer(forKey: "record-bouchons")
    private final class Goutte {
        let noeud: SKShapeNode
        var vy: CGFloat
        init(_ n: SKShapeNode, _ vy: CGFloat) { noeud = n; self.vy = vy }
    }
    private var gouttes: [Goutte] = []
    private var avantGoutte: Double = 2
    private var eclats: [(SKShapeNode, Double)] = []
    private var aspiration: CGFloat = 0
    private var aspires: [(SKSpriteNode, CGPoint, Double)] = []

    // MARK: Ce qu'on lit
    private let titre = SKLabelNode()
    private let sousTitre = SKLabelNode()
    private let aide = SKLabelNode()
    private let annonce = SKLabelNode()
    private var annonceJusqua: Double = 0

    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)

    init(bureau: Bureau, papier: ScenePapier) {
        self.bureau = bureau
        self.papier = papier
        apparition = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        ks = min(1.5, k)
        let pixel = 3.4 * min(1.5, k)
        textures = SceneJeu.motifs.map { SceneJeu.texture($0, pixel: pixel) }
        taillePerso = CGSize(width: 10 * pixel, height: 11 * pixel)
        super.init(size: bureau.taille)
        backgroundColor = .clear
        scaleMode = .resizeFill
        construire()
        placerAuDepart()
    }

    required init?(coder: NSCoder) { fatalError() }

    private var plancher: CGFloat { bureau.hautDock > 8 ? bureau.hautDock : 0 }
    private var g: CGFloat { 2100 * ks }
    private var vitesse: CGFloat { 72 * ks }
    private var hauteurSaut: CGFloat { 150 * ks }
    private var marcheMax: CGFloat { 10 * ks }

    // MARK: Construction

    private func construire() {
        encoche.fillColor = .black
        encoche.strokeColor = .clear
        encoche.zPosition = 11
        addChild(encoche)
        // Bouchon planté dans l'encoche : son bout de liège dépasse dessous
        liege.fillColor = NSColor(srgbRed: 0.79, green: 0.57, blue: 0.37, alpha: 1)
        liege.strokeColor = .black
        liege.lineWidth = 2
        liege.zPosition = 12
        liege.isHidden = true
        addChild(liege)
        perso.size = taillePerso
        perso.anchorPoint = CGPoint(x: 0.5, y: 0)
        perso.texture = textures[0]
        perso.zPosition = 30
        addChild(perso)
        etiquette(titre, 64, .black)
        titre.position = CGPoint(x: size.width / 2, y: size.height * 0.55)
        etiquette(sousTitre, 18, .medium)
        sousTitre.position = CGPoint(x: size.width / 2, y: size.height * 0.55 - 40)
        etiquette(aide, 20, .bold)
        aide.position = CGPoint(x: size.width / 2, y: size.height * 0.5)
        // sur une pastille sombre : lisible par-dessus n'importe quelle fenêtre
        let pastille = SKShapeNode(rect: CGRect(x: -330, y: -22, width: 660, height: 44), cornerRadius: 22)
        pastille.fillColor = NSColor.black.withAlphaComponent(0.62)
        pastille.strokeColor = .clear
        pastille.zPosition = -2
        aide.addChild(pastille)
        aide.text = "Déplace tes fenêtres : bâtis-lui un chemin jusqu’à l’encoche"
        etiquette(annonce, 16, .bold)
        for l in [titre, sousTitre, aide, annonce] { addChild(l) }
        titre.isHidden = true
        sousTitre.isHidden = true
        annonce.isHidden = true
    }

    private func etiquette(_ l: SKLabelNode, _ taille: CGFloat, _ graisse: NSFont.Weight) {
        l.fontName = NSFont.systemFont(ofSize: taille, weight: graisse).fontName
        l.fontSize = taille
        l.fontColor = .white
        l.verticalAlignmentMode = .center
        l.zPosition = 50
        let ombre = SKLabelNode()
        ombre.fontName = l.fontName
        ombre.fontSize = taille
        ombre.fontColor = NSColor.black.withAlphaComponent(0.6)
        ombre.verticalAlignmentMode = .center
        ombre.position = CGPoint(x: 0, y: -1.5)
        ombre.zPosition = -1
        ombre.name = "ombre"
        l.addChild(ombre)
    }

    private func ecrire(_ l: SKLabelNode, _ texte: String) {
        guard l.text != texte else { return }
        l.text = texte
        (l.childNode(withName: "ombre") as? SKLabelNode)?.text = texte
    }

    private func annoncer(_ t: String, pendant d: Double = 2.4) {
        ecrire(annonce, t)
        annonce.isHidden = false
        annonceJusqua = temps + d
    }

    /// Il part du Dock, d'un bord puis de l'autre à chaque manche.
    private func placerAuDepart() {
        depart += 1
        let gauche = depart % 2 == 1
        p = CGPoint(x: gauche ? 60 * ks : size.width - 60 * ks, y: plancher)
        sens = gauche ? 1 : -1
        v = .zero
        auSol = true
        support = SceneJeu.sol
        etourdi = 0
        perso.isHidden = false
        perso.alpha = 1
    }

    // MARK: La boucle

    override func update(_ maintenant: TimeInterval) {
        let dt = dernier == 0 ? 1 / 60 : min(1 / 20, maintenant - dernier)
        dernier = maintenant
        if !enPause { avancer(dt) }
    }

    func simuler(_ secondes: Double) {
        var t = 0.0
        while t < secondes { avancer(1 / 60); t += 1 / 60 }
    }

    func avancer(_ dt: Double) {
        temps += dt
        lireTerrain(dt)
        switch phase {
        case .arrivee:
            apparition = min(1, apparition + CGFloat(dt / 0.7))
            if apparition >= 1 { phase = .route }
        case .route:
            deplacer(dt)
            fuir(dt)
            if papier.reste < 0.5 { perdre() }
        case .bouche:
            bouchee -= dt
            if bouchee <= 0 { deboucher() }
        case .perdu:
            aspirer(dt)
        }
        gouttesTombent(dt)
        eclats = eclats.compactMap { (n, t) in
            let t2 = t + dt
            n.setScale(1 + CGFloat(t2) * 5)
            n.alpha = CGFloat(max(0, 1 - t2 / 0.3))
            if t2 > 0.3 { n.removeFromParent(); return nil }
            return (n, t2)
        }
        dessiner()
        if temps > annonceJusqua { annonce.isHidden = true }
        surInfos?("Bouchons \(bouchons) · record \(max(record, bouchons)) · bureau \(Int((papier.reste * 100).rounded())) %")
    }

    // MARK: Le terrain : tes fenêtres

    private func lireTerrain(_ dt: Double) {
        avantLecture -= dt
        guard avantLecture <= 0 else { return }
        let ecart = max(dt, 1 / 30 - avantLecture)
        avantLecture = 1 / 30
        let nouvelles = fenetresFictives ?? Fenetres.lire(bureau.ecran)
        // debout sur une fenêtre qu'on déplace : il est emporté (trop vite, il perd l'équilibre)
        if auSol, let s = support, s != SceneJeu.sol {
            if let avant = fenetres.first(where: { $0.id == s }), let apres = nouvelles.first(where: { $0.id == s }) {
                let d = CGVector(dx: apres.cadre.minX - avant.cadre.minX, dy: apres.cadre.maxY - avant.cadre.maxY)
                if d.dx != 0 || d.dy != 0 {
                    let vitesseFenetre = hypot(d.dx, d.dy) / CGFloat(ecart)
                    if vitesseFenetre > 1700 * ks {
                        auSol = false
                        support = nil
                        v = CGVector(dx: d.dx / CGFloat(ecart) * 0.35, dy: max(0, d.dy / CGFloat(ecart) * 0.35))
                        annoncer("Trop vite ! Il a perdu l’équilibre")
                    } else {
                        p.x += d.dx
                        p.y += d.dy
                    }
                }
            } else {
                // sa fenêtre a disparu (fermée, réduite) : il tombe
                auSol = false
                support = nil
            }
        }
        fenetres = nouvelles
    }

    /// Le haut d'une fenêtre se voit-il en ce point (pas caché par une fenêtre devant) ?
    private func visible(_ x: CGFloat, _ y: CGFloat, indice: Int) -> Bool {
        for j in 0..<indice where fenetres[j].cadre.insetBy(dx: -1, dy: -1).contains(CGPoint(x: x, y: y + 2)) { return false }
        return true
    }

    /// La surface la plus haute sous ce point, à au plus `tolerance` au-dessus des pieds : (hauteur, support).
    private func surface(sous x: CGFloat, _ y: CGFloat, tolerance: CGFloat) -> (CGFloat, Int)? {
        var meilleure: (CGFloat, Int)?
        if plancher <= y + tolerance { meilleure = (plancher, SceneJeu.sol) }
        for (i, f) in fenetres.enumerated() {
            let haut = f.cadre.maxY
            guard x >= f.cadre.minX, x <= f.cadre.maxX, haut <= y + tolerance, visible(x, haut, indice: i) else { continue }
            if meilleure == nil || haut > meilleure!.0 { meilleure = (haut, f.id) }
        }
        return meilleure
    }

    /// Une fenêtre pleine devant lui, à hauteur de corps : (son haut, son identifiant).
    private func obstacle(_ x: CGFloat, _ y: CGFloat) -> (CGFloat, Int)? {
        let corps = CGRect(x: x - 1, y: y + 3, width: 2, height: taillePerso.height - 6)
        var res: (CGFloat, Int)?
        for f in fenetres where f.cadre.intersects(corps) {
            if res == nil || f.cadre.maxY > res!.0 { res = (f.cadre.maxY, f.id) }
        }
        return res
    }

    // MARK: Bouchon marche

    private func deplacer(_ dt: Double) {
        etourdi = max(0, etourdi - dt)
        let demi = taillePerso.width / 2
        // il arrive dans l'encoche (en marchant ou d'un saut) : bouché !
        let e0 = bureau.encoche
        if p.y + taillePerso.height * 0.6 >= e0.minY, abs(p.x - e0.midX) < e0.width / 2 {
            boucher()
            return
        }
        if auSol {
            guard etourdi <= 0 else { return }
            let devant = p.x + sens * (demi + 2)
            // sous l'encoche et assez près : il saute dedans
            let e = bureau.encoche
            if abs(p.x - e.midX) < e.width / 2 - demi, e.minY - p.y < hauteurSaut, e.minY - p.y > taillePerso.height * 0.5 {
                sauterVers(hauteur: e.minY - p.y + 10, vx: 0)
                return
            }
            if let (haut, id) = obstacle(devant, p.y) {
                let h = haut - p.y
                if h <= marcheMax {
                    p.y = haut
                    support = id
                } else if h <= hauteurSaut, obstacle(devant, haut) == nil {
                    sauterVers(hauteur: h + 28 * ks, vx: sens * vitesse * 1.3)
                    return
                } else {
                    sens = -sens
                    return
                }
            } else if surface(sous: devant, p.y, tolerance: 2) == nil || (surface(sous: devant, p.y, tolerance: 2)!.0 < p.y - 2) {
                // un bord : un saut vers une autre fenêtre ? sinon, il descend si ce n'est pas trop haut
                if let (cx, cy) = cibleDeSaut() {
                    let h = cy - p.y
                    let haut = max(h, 0) + 26 * ks
                    let vy = sqrt(2 * g * haut)
                    let t = (vy + sqrt(max(0, vy * vy - 2 * g * h))) / g
                    sauterVers(hauteur: haut, vx: (cx - p.x) / max(0.2, t))
                    return
                }
                let dessous = surface(sous: devant + sens * 4, p.y - 1, tolerance: 0)
                if dessous == nil || p.y - dessous!.0 > 300 * ks { sens = -sens; return }
            }
            p.x += sens * vitesse * CGFloat(dt)
            if p.x < demi + 4 || p.x > size.width - demi - 4 { sens = -sens; p.x = max(demi + 4, min(size.width - demi - 4, p.x)) }
            if let (haut, id) = surface(sous: p.x, p.y, tolerance: 3), abs(haut - p.y) <= 3 {
                p.y = haut
                support = id
            } else {
                auSol = false
                support = nil
                v = CGVector(dx: sens * vitesse, dy: 0)
            }
            marche += dt
        } else {
            let avant = p.y
            v.dy -= g * CGFloat(dt)
            p.x += v.dx * CGFloat(dt)
            p.y += v.dy * CGFloat(dt)
            p.x = max(demi + 4, min(size.width - demi - 4, p.x))
            // il se pose : sur le haut d'une fenêtre franchi en descendant
            if v.dy <= 0, let (haut, id) = surface(sous: p.x, avant, tolerance: 1), haut <= avant + 1, haut >= p.y {
                p.y = haut
                support = id
                auSol = true
                v = .zero
                return
            }
            // contre une fenêtre par le côté : il glisse le long, sans perdre son élan (passé au-dessus, il repart)
            if let (haut, _) = obstacle(p.x + (v.dx >= 0 ? demi : -demi), p.y), haut > p.y + 2 {
                p.x -= v.dx * CGFloat(dt)
                // en redescendant contre la paroi, l'élan ne sert plus
                if v.dy < 0, haut > p.y + marcheMax { v.dx = 0 }
            }

        }
    }

    /// Une fenêtre à atteindre d'un saut, devant lui : (x, hauteur) du point où il se posera.
    private func cibleDeSaut() -> (CGFloat, CGFloat)? {
        var meilleure: (CGFloat, CGFloat, CGFloat)?
        for (i, f) in fenetres.enumerated() {
            let haut = f.cadre.maxY
            guard haut - p.y <= hauteurSaut - 10 * ks, p.y - haut <= 300 * ks, f.id != support else { continue }
            let bord = sens > 0 ? f.cadre.minX + 14 * ks : f.cadre.maxX - 14 * ks
            let dx = (bord - p.x) * sens
            guard dx > 0, dx < 280 * ks, visible(bord, haut, indice: i) else { continue }
            // la plus haute d'abord : on grimpe
            let note = haut - dx * 0.2
            if meilleure == nil || note > meilleure!.2 { meilleure = (bord, haut, note) }
        }
        return meilleure.map { ($0.0, $0.1) }
    }

    private func sauterVers(hauteur h: CGFloat, vx: CGFloat) {
        auSol = false
        support = nil
        v = CGVector(dx: vx, dy: sqrt(2 * g * max(10, h)))
    }

    // MARK: La fuite

    private func fuir(_ dt: Double) {
        avantGoutte -= dt
        guard avantGoutte <= 0 else { return }
        avantGoutte = max(0.16, 0.95 - 0.09 * Double(manche)) * Double.random(in: 0.5...1.5)
        let e = bureau.encoche
        let n = SKShapeNode(ellipseOf: CGSize(width: 9 * ks, height: 13 * ks))
        n.fillColor = .black
        n.strokeColor = NSColor.white.withAlphaComponent(0.85)
        n.lineWidth = 1.5
        n.position = CGPoint(x: e.midX + CGFloat.random(in: -(e.width / 2 - 14)...(e.width / 2 - 14)), y: e.minY - 4)
        n.zPosition = 26
        addChild(n)
        gouttes.append(Goutte(n, -(120 + 18 * CGFloat(manche)) * ks))
    }

    private func gouttesTombent(_ dt: Double) {
        let corps = CGRect(x: p.x - taillePerso.width / 2, y: p.y, width: taillePerso.width, height: taillePerso.height)
        gouttes.removeAll { goutte in
            let avant = goutte.noeud.position.y
            goutte.vy -= 700 * ks * CGFloat(dt)
            goutte.noeud.position.y += goutte.vy * CGFloat(dt)
            let q = goutte.noeud.position
            // sur Bouchon : il chute
            if phase == .route, !perso.isHidden, corps.insetBy(dx: -3, dy: -3).contains(q) {
                etourdi = 0.9
                auSol = false
                support = nil
                v = CGVector(dx: (q.x < p.x ? 1 : -1) * 180 * ks, dy: 220 * ks)
                eclat(q, rouge)
                annoncer("Une goutte l’a fait tomber")
                goutte.noeud.removeFromParent()
                return true
            }
            // sur une fenêtre : elle s'écrase (tes fenêtres sont des parapluies)
            for (i, f) in fenetres.enumerated() {
                let haut = f.cadre.maxY
                if q.x >= f.cadre.minX, q.x <= f.cadre.maxX, avant >= haut, q.y < haut, visible(q.x, haut, indice: i) {
                    eclat(CGPoint(x: q.x, y: haut), NSColor.white)
                    goutte.noeud.removeFromParent()
                    return true
                }
            }
            // sur le bureau nu : elle brûle le fond d'écran
            if q.y < plancher + 4 {
                bruler(CGPoint(x: q.x, y: max(q.y, plancher + 2)))
                goutte.noeud.removeFromParent()
                return true
            }
            return false
        }
    }

    private func bruler(_ p: CGPoint) {
        guard let i = papier.indiceSous(p) else { return }
        let (c, r) = papier.colonneRangee(i)
        for (dc, dr) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)] where Bool.random() || (dc == 0 && dr == 0) {
            if let j = papier.indice(c + dc, r + dr) { papier.manger(j) }
        }
        eclat(p, NSColor(srgbRed: 1, green: 0.6, blue: 0.2, alpha: 1))
    }

    private func eclat(_ p: CGPoint, _ couleur: NSColor) {
        let n = SKShapeNode(circleOfRadius: 4)
        n.strokeColor = couleur
        n.lineWidth = 2
        n.fillColor = .clear
        n.position = p
        n.zPosition = 29
        addChild(n)
        eclats.append((n, 0))
    }

    // MARK: Bouché, débouché

    private func boucher() {
        phase = .bouche
        bouchee = 3.2
        bouchons += 1
        if bouchons > record { record = bouchons; UserDefaults.standard.set(record, forKey: "record-bouchons") }
        perso.isHidden = true
        liege.isHidden = false
        annoncer(bouchons == 1 ? "Bouché ! La fuite s’arrête" : "Bouché ! \(bouchons) bouchons")
    }

    private func deboucher() {
        // pop : le bouchon saute, la fuite reprend, plus fort
        liege.isHidden = true
        eclat(CGPoint(x: bureau.encoche.midX, y: bureau.encoche.minY), .white)
        manche += 1
        annoncer("Pop ! Elle fuit de nouveau, plus fort")
        placerAuDepart()
        phase = .route
    }

    private func perdre() {
        phase = .perdu
        perso.isHidden = true
        for gt in gouttes { gt.noeud.removeFromParent() }
        gouttes = []
        ecrire(titre, "Aspiré")
        ecrire(sousTitre, "\(bouchons) bouchon\(bouchons > 1 ? "s" : "") · espace ou « Recommencer » pour rejouer")
        titre.isHidden = false
        sousTitre.isHidden = false
    }

    /// Perdu : elle aspire ton fond d'écran, rangée après rangée, du haut vers le bas (elle ne change pas de taille).
    private func aspirer(_ dt: Double) {
        aspiration = min(1, aspiration + CGFloat(dt / 2.4))
        let jusqua = Int(CGFloat(papier.rangees) * (1 - aspiration))
        let cible = CGPoint(x: bureau.encoche.midX, y: bureau.encoche.midY)
        for r in stride(from: papier.rangees - 1, through: max(0, jusqua), by: -1) {
            for c in 0..<papier.colonnes {
                guard let i = papier.indice(c, r), papier.present[i] else { continue }
                papier.manger(i)
                guard (c + r) % 4 == 0 else { continue }
                let t = papier.tuiles[i]
                let n = SKSpriteNode(texture: t.texture, size: t.size)
                n.position = papier.centre(i)
                n.zPosition = 20
                addChild(n)
                aspires.append((n, n.position, 0))
            }
        }
        aspires = aspires.compactMap { (n, depart, t) in
            let t2 = t + dt
            let u = CGFloat(min(1, t2 / 0.7))
            let e = u * u
            n.position = CGPoint(x: depart.x + (cible.x - depart.x) * e, y: depart.y + (cible.y - depart.y) * e)
            n.setScale(1 - 0.85 * e)
            n.zRotation = u * 3
            if u >= 1 { n.removeFromParent(); return nil }
            return (n, depart, t2)
        }
    }

    func recommencer() {
        guard phase == .perdu || phase == .route else { return }
        for i in 0..<papier.total { papier.rendre(i) }
        for gt in gouttes { gt.noeud.removeFromParent() }
        for (n, _, _) in aspires { n.removeFromParent() }
        gouttes = []
        aspires = []
        aspiration = 0
        manche = 1
        bouchons = 0
        avantGoutte = 2
        titre.isHidden = true
        sousTitre.isHidden = true
        liege.isHidden = true
        depart = 0
        placerAuDepart()
        phase = .route
    }

    /// Pour la capture : où en est la partie.
    var resume: String {
        "phase \(phase) · \(Int(temps)) s · manche \(manche) · bouchons \(bouchons) · Bouchon \(Int(p.x)),\(Int(p.y)) \(auSol ? "au sol" : "en l’air") · fond \(Int(papier.reste * 100)) %"
    }

    // MARK: Dessin

    private func dessiner() {
        let e = bureau.encoche
        let w = e.width * apparition
        let r = min(10, e.height * 0.35)
        let haut = size.height + 3
        let chemin = CGMutablePath()
        chemin.move(to: CGPoint(x: e.midX - w / 2, y: haut))
        chemin.addLine(to: CGPoint(x: e.midX - w / 2, y: e.minY + r))
        chemin.addQuadCurve(to: CGPoint(x: e.midX - w / 2 + r, y: e.minY), control: CGPoint(x: e.midX - w / 2, y: e.minY))
        chemin.addLine(to: CGPoint(x: e.midX + w / 2 - r, y: e.minY))
        chemin.addQuadCurve(to: CGPoint(x: e.midX + w / 2, y: e.minY + r), control: CGPoint(x: e.midX + w / 2, y: e.minY))
        chemin.addLine(to: CGPoint(x: e.midX + w / 2, y: haut))
        chemin.closeSubpath()
        encoche.path = w > 1 ? chemin : nil
        let lw = 26 * ks, lh = 12 * ks
        liege.path = CGPath(roundedRect: CGRect(x: e.midX - lw / 2, y: e.minY - lh + 3, width: lw, height: lh),
                            cornerWidth: 4, cornerHeight: 4, transform: nil)
        // Bouchon : il marche (deux images), saute, titube quand une goutte l'a eu
        perso.position = p
        perso.xScale = sens >= 0 ? 1 : -1
        if !auSol { perso.texture = textures[2] }
        else if etourdi > 0 { perso.texture = textures[2]; perso.zRotation = CGFloat(sin(temps * 30)) * 0.15 }
        else { perso.texture = textures[Int(marche * 8) % 2]; perso.zRotation = 0 }
        if auSol, etourdi <= 0 { perso.zRotation = 0 }
        aide.alpha = CGFloat(max(0, min(1, (10 - temps) / 1.5)))
        aide.isHidden = phase != .route && phase != .arrivee
        annonce.position = CGPoint(x: size.width / 2, y: size.height * 0.62)
    }

    // MARK: Le dessin de Bouchon

    /// c liège, d liège foncé, k noir, w blanc ; trois images : deux pas, un saut.
    private static let motifs: [[String]] = [
        ["..kkkkkk..",
         ".kccdccck.",
         "kccccccdck",
         "kcwkccwkck",
         "kcccccccck",
         "kcdcccccck",
         "kccccdccck",
         ".kccccccck",
         "..kkkkkkk.",
         "..k....k..",
         ".kk....kk."],
        ["..kkkkkk..",
         ".kccdccck.",
         "kccccccdck",
         "kcwkccwkck",
         "kcccccccck",
         "kcdcccccck",
         "kccccdccck",
         ".kccccccck",
         "..kkkkkkk.",
         "...k..k...",
         "...kk.kk.."],
        ["..kkkkkk..",
         ".kccdccck.",
         "kccccccdck",
         "kcwkccwkck",
         "kcccccccck",
         "kcdcccccck",
         "kccccdccck",
         ".kccccccck",
         "..kkkkkkk.",
         ".k......k.",
         "k........k"],
    ]

    private static func texture(_ motif: [String], pixel: CGFloat) -> SKTexture {
        let echelle: CGFloat = 2
        let c = pixel * echelle
        let lignes = motif.count, cols = motif[0].count
        let w = Int(CGFloat(cols) * c), h = Int(CGFloat(lignes) * c)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let couleurs: [Character: CGColor] = [
            "c": CGColor(srgbRed: 0.79, green: 0.57, blue: 0.37, alpha: 1),
            "d": CGColor(srgbRed: 0.61, green: 0.42, blue: 0.24, alpha: 1),
            "k": CGColor(gray: 0, alpha: 1),
            "w": CGColor(gray: 1, alpha: 1),
        ]
        for (r, l) in motif.enumerated() {
            for (col, ch) in l.enumerated() {
                guard let couleur = couleurs[ch] else { continue }
                ctx.setFillColor(couleur)
                ctx.fill(CGRect(x: CGFloat(col) * c, y: CGFloat(h) - CGFloat(r + 1) * c, width: c, height: c))
            }
        }
        let t = SKTexture(cgImage: ctx.makeImage()!)
        t.filteringMode = .nearest
        return t
    }
}
