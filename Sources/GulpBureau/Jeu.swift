import AppKit
import SpriteKit

/// Le jeu, par-dessus le bureau (fenêtre transparente au-dessus même de la barre des menus).
///
/// Game design (23/10, après les retours d'Erwan : « il faudrait que le monstre balance des trucs qu'on doit éviter »,
/// « à la Space Invaders », « pas un copié-collé de la version mobile : son propre gameplay ; l'idée de base, c'est
/// se servir de l'encoche ») : l'ENCOCHE est l'adversaire. Pas de visage, pas de langue : un trou noir en haut de
/// l'écran.
/// - Elle s'ouvre et relâche des vagues d'envahisseurs en pixels, qui se rangent en formation et descendent.
/// - Elle ne grossit jamais (Erwan, 23/10 : « ne pas faire grossir le monstre ») : une encoche reste une encoche.
/// - Une vague qui atteint ton Dock te coûte une vie ; une bombe aussi. Plus de vies : elle aspire ton bureau.
/// - Ta riposte : abattre les envahisseurs (deux tirs à l'écran au plus), et tirer DANS l'encoche quand elle s'ouvre :
///   elle se referme net et sa rafale s'arrête (+50). Le risque payant : rester au centre, sous ce qu'elle crache.
/// - Les bombes qui te ratent brûlent le fond d'écran : il garde les cicatrices de la bataille.
/// - Sans fin : des vagues de plus en plus larges et rapides, un score, un record.
/// Les mouvements sont calculés à la main (`avancer`) : la capture peut rejouer une partie.
final class SceneJeu: SKScene {
    enum Phase { case arrivee, jeu, perdu }

    let bureau: Bureau
    let papier: ScenePapier
    var touches: Set<UInt16> = []
    var robot = false
    var robotSansTir = false
    var enPause = false { didSet { pauseLabel.isHidden = !enPause } }
    private(set) var phase = Phase.arrivee
    private var temps: Double = 0
    private var dernier: TimeInterval = 0
    /// À l'échelle de l'écran : un MacBook = 1, un grand écran jusqu'à 2,2.
    private let k: CGFloat

    // MARK: L'encoche
    private let encoche = SKShapeNode()
    private let gouffre = SKShapeNode()
    private let lueur = SKShapeNode()
    /// 0 → 1 : elle s'ouvre (le gouffre sous la barre des menus) ; elle se referme d'elle-même.
    private var ouverture: CGFloat = 0
    private var ouverteJusqua: Double = 0
    /// Sur un Mac sans encoche, elle se dessine d'abord (0 → 1).
    private var apparition: CGFloat
    private var secousse: Double = 0
    private var prochainBaillement: Double = 7
    /// La fin : ton fond d'écran aspiré dans l'encoche, du haut vers le bas (0 → 1).
    private var aspiration: CGFloat = 0
    private var aspires: [(SKSpriteNode, CGPoint, Double)] = []
    /// Les projectiles à retirer en fin d'image (on ne vide pas la liste pendant qu'on la parcourt).
    private var nettoyer = false

    // MARK: Ses envahisseurs
    private var formation: Formation?
    private var vague = 0
    private var avantVague: Double = 1.6
    private var avantBombe: Double = 1.5

    // MARK: Toi
    private let vaisseau = SKShapeNode()
    private var x: CGFloat = 0
    private var vx: CGFloat = 0
    private var rechargement: Double = 0
    private var vies = 3
    private var intouchable: Double = 0
    private var lasers: [SKShapeNode] = []
    private var score = 0
    private var record = UserDefaults.standard.integer(forKey: "record")

    private final class Projectile {
        let noeud: SKNode
        var v: CGVector
        let rayon: CGFloat
        var t: Double = 0
        init(_ n: SKNode, _ v: CGVector, rayon: CGFloat) { noeud = n; self.v = v; self.rayon = rayon }
    }
    private var projectiles: [Projectile] = []
    /// Pour la capture : ce qui t'a coûté tes vies.
    private var pertesBombe = 0
    private var pertesDock = 0
    private var eclats: [(SKShapeNode, Double)] = []
    private var differes: [(Double, () -> Void)] = []

    // MARK: Ce qu'on lit
    private let vieNoeuds = [SKShapeNode(), SKShapeNode(), SKShapeNode()]
    private let infos = SKLabelNode()
    private let scoreLabel = SKLabelNode()
    private let titre = SKLabelNode()
    private let sousTitre = SKLabelNode()
    private let aide = SKLabelNode()
    private let pauseLabel = SKLabelNode()
    private let annonce = SKLabelNode()
    private var finDepuis: Double = 0

    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)
    private let braise = NSColor(srgbRed: 0.42, green: 0.05, blue: 0.08, alpha: 1)
    private let cyan = NSColor(srgbRed: 0.35, green: 0.95, blue: 1, alpha: 1)

    init(bureau: Bureau, papier: ScenePapier) {
        self.bureau = bureau
        self.papier = papier
        apparition = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        super.init(size: bureau.taille)
        backgroundColor = .clear
        scaleMode = .resizeFill
        x = size.width / 2
        construire()
    }

    required init?(coder: NSCoder) { fatalError() }

    private var sol: CGFloat { bureau.hautDock > 8 ? bureau.hautDock + 18 : 46 }
    private var largeur: CGFloat { bureau.encoche.width }
    /// Le centre du gouffre, sous la barre des menus.
    private var bouche: CGPoint { CGPoint(x: bureau.encoche.midX, y: bureau.encoche.minY - 6) }

    // MARK: Construction

    private func construire() {
        gouffre.fillColor = .black
        gouffre.strokeColor = .clear
        gouffre.zPosition = 10
        addChild(gouffre)
        lueur.fillColor = braise
        lueur.strokeColor = .clear
        lueur.zPosition = 12
        lueur.alpha = 0
        addChild(lueur)
        encoche.fillColor = .black
        encoche.strokeColor = .clear
        encoche.zPosition = 11
        addChild(encoche)

        // le curseur de la souris, devenu vaisseau : il tire par sa pointe
        let contour: [(CGFloat, CGFloat)] = [(0, 0), (0, -17), (4, -13), (7, -20), (9.4, -19), (6.4, -12.2), (12, -12.2)]
        let fleche = CGMutablePath()
        fleche.addLines(between: contour.map { CGPoint(x: $0.0 * 2, y: $0.1 * 2) })
        fleche.closeSubpath()
        vaisseau.path = fleche
        vaisseau.fillColor = .white
        vaisseau.strokeColor = .black
        vaisseau.lineWidth = 2.2
        vaisseau.lineJoin = .round
        vaisseau.zPosition = 30
        vaisseau.setScale(min(1.4, k))
        addChild(vaisseau)
        for (n, v) in vieNoeuds.enumerated() {
            v.path = fleche
            v.setScale(0.45)
            v.fillColor = .white
            v.strokeColor = .black
            v.lineWidth = 3
            v.position = CGPoint(x: 26 + CGFloat(n) * 16, y: sol - 4)
            v.zPosition = 40
            addChild(v)
        }
        etiquette(infos, 13, .semibold)
        infos.horizontalAlignmentMode = .left
        infos.position = CGPoint(x: 80, y: sol - 22)
        etiquette(scoreLabel, 13, .semibold)
        scoreLabel.horizontalAlignmentMode = .right
        scoreLabel.position = CGPoint(x: size.width - 24, y: sol - 22)
        etiquette(titre, 72, .black)
        titre.position = CGPoint(x: size.width / 2, y: size.height * 0.52)
        etiquette(sousTitre, 18, .medium)
        sousTitre.position = CGPoint(x: size.width / 2, y: size.height * 0.52 - 42)
        etiquette(aide, 14, .semibold)
        aide.position = CGPoint(x: size.width / 2, y: sol + 70)
        aide.text = "← →  bouger     espace  tirer     échap  quitter"
        etiquette(pauseLabel, 15, .semibold)
        pauseLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.4)
        pauseLabel.text = "Pause · reviens sur GULP pour reprendre"
        pauseLabel.isHidden = true
        etiquette(annonce, 16, .bold)
        annonce.isHidden = true
        for l in [infos, scoreLabel, titre, sousTitre, aide, pauseLabel, annonce] { addChild(l) }
        titre.isHidden = true
        sousTitre.isHidden = true
        ecrireTout()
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
        ombre.fontColor = NSColor.black.withAlphaComponent(0.55)
        ombre.verticalAlignmentMode = .center
        ombre.position = CGPoint(x: 0, y: -1.5)
        ombre.zPosition = -1
        ombre.name = "ombre"
        l.addChild(ombre)
    }

    private func ecrire(_ l: SKLabelNode, _ texte: String) {
        guard l.text != texte else { return }
        l.text = texte
        if let o = l.childNode(withName: "ombre") as? SKLabelNode {
            o.text = texte
            o.horizontalAlignmentMode = l.horizontalAlignmentMode
        }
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
        intouchable = max(0, intouchable - dt)
        secousse = max(0, secousse - dt)
        differes = differes.compactMap { (t, f) in
            let t2 = t - dt
            if t2 <= 0 { f(); return nil }
            return (t2, f)
        }
        switch phase {
        case .arrivee:
            // l'encoche fabriquée se dessine ; la vraie est déjà là
            apparition = min(1, apparition + CGFloat(dt / 0.7))
            if apparition >= 1, temps > 1 { phase = .jeu }
        case .jeu:
            vagues(dt)
            bailler(dt)
        case .perdu:
            finDepuis += dt
            aspirer(dt)
        }
        if temps >= ouverteJusqua { ouverture += (0 - ouverture) * CGFloat(min(1, dt * 5)) }
        else { ouverture += (1 - ouverture) * CGFloat(min(1, dt * 9)) }
        piloter(dt)
        tirs(dt)
        projectilesTombent(dt)
        eclats = eclats.compactMap { (n, t) in
            let t2 = t + dt
            n.setScale(1 + CGFloat(t2) * 6)
            n.alpha = CGFloat(max(0, 1 - t2 / 0.25))
            if t2 > 0.25 { n.removeFromParent(); return nil }
            return (n, t2)
        }
        dessinerEncoche()
        ecrireTout()
        if nettoyer {
            nettoyer = false
            for p in projectiles { p.noeud.removeFromParent() }
            projectiles = []
        }
    }

    private func differer(_ t: Double, _ f: @escaping () -> Void) { differes.append((t, f)) }

    // MARK: Les vagues

    private func vagues(_ dt: Double) {
        guard let f = formation else {
            avantVague -= dt
            // elle s'ouvre un peu avant : on la voit venir
            if avantVague < 0.6 { ouvrir(pendant: 1.4) }
            if avantVague <= 0 { lancerVague() }
            return
        }
        if f.avancer(dt, vitesse: 30 * k * (1 + 0.15 * CGFloat(vague)), largeur: size.width, sol: sol + 34) {
            // ils ont atteint ton Dock : une vie de moins, et la vague repart dans l'encoche
            for m in f.membres where m.vivant { eclat(m.noeud.position, rouge) }
            f.vider()
            formation = nil
            vies -= 1
            pertesDock += 1
            intouchable = 1.6
            secousse = 0.4
            if vies <= 0 { perdre(); return }
            annoncer("Ils ont atteint ton Dock : une vie de moins")
            avantVague = 2.4
            return
        }
        avantBombe -= dt
        if avantBombe <= 0, let m = f.tireur() {
            avantBombe = max(0.3, 1.15 - 0.08 * Double(vague)) * Double.random(in: 0.6...1.4)
            bombe(depuis: CGPoint(x: m.noeud.position.x, y: m.noeud.position.y - f.taille.height / 2),
                  vitesse: (215 + 16 * CGFloat(vague)) * sqrt(min(1.3, k)))
        }
        if f.enPlace, f.vivants == 0 {
            f.vider()
            formation = nil
            score += 100 * vague
            if vague % 3 == 0, vies < 3 {
                // toutes les trois vagues, une vie offerte
                vies += 1
                annoncer("Vague \(vague) nettoyée · +\(100 * vague) · une vie de plus")
            } else {
                annoncer("Vague \(vague) nettoyée · +\(100 * vague)")
            }
            avantVague = 2.4
        }
    }

    private func lancerVague() {
        vague += 1
        let colonnes = min(11, 5 + vague), rangs = min(5, 1 + (vague + 1) / 2)
        formation = Formation(dans: self, depuis: bouche, colonnes: colonnes, rangs: rangs,
                              haut: bureau.encoche.minY - 70 * min(1.4, k), k: k)
        avantBombe = 1.6
        ouvrir(pendant: 1.2)
    }

    /// Entre deux vagues aussi, elle bâille : elle s'ouvre et crache une rafale de bombes sous elle. Ouverte, elle est
    /// vulnérable : un tir dans le gouffre la fait rétrécir.
    private func bailler(_ dt: Double) {
        prochainBaillement -= dt
        guard prochainBaillement <= 0 else { return }
        prochainBaillement = Double.random(in: 5.5...8.5) * max(0.55, 1 - Double(vague) * 0.05)
        ouvrir(pendant: 1.8)
        for n in 0..<(2 + min(5, vague / 2)) {
            differer(Double(n) * 0.22 + 0.4) { [weak self] in
                guard let self, self.phase == .jeu, self.temps < self.ouverteJusqua else { return }
                let p = CGPoint(x: self.bouche.x + CGFloat.random(in: -40...40) * self.k, y: self.bouche.y - 10)
                self.bombe(depuis: p, vitesse: 250 * sqrt(min(1.3, self.k)), angle: -.pi / 2 + CGFloat.random(in: -0.2...0.2))
            }
        }
    }

    private func ouvrir(pendant d: Double) { ouverteJusqua = max(ouverteJusqua, temps + d) }

    private func annoncer(_ t: String) {
        ecrire(annonce, t)
        annonce.isHidden = false
        differer(2.2) { [weak self] in self?.annonce.isHidden = true }
    }

    // MARK: Les bombes

    /// Une bombe : un éclat noir de l'encoche, cerné de blanc (lisible sur le fond comme sur le vide).
    private func bombe(depuis p: CGPoint, vitesse v: CGFloat, angle a: CGFloat = -.pi / 2) {
        guard phase == .jeu else { return }
        let c = 9 * min(1.3, k)
        let n = SKShapeNode(rect: CGRect(x: -c / 2, y: -c, width: c, height: c * 2), cornerRadius: 1.5)
        n.fillColor = .black
        n.strokeColor = .white
        n.lineWidth = 1.8
        n.position = p
        n.zPosition = 26
        addChild(n)
        projectiles.append(Projectile(n, CGVector(dx: cos(a) * v, dy: sin(a) * v), rayon: c * 0.8))
    }

    private func projectilesTombent(_ dt: Double) {
        let ks = min(1.4, k)
        // ton point faible : un petit rond au cœur du curseur (on frôle sans être touché)
        let coeur = CGPoint(x: x + 7 * ks, y: sol - 15 * ks)
        let rayonCoeur = 6 * ks
        projectiles.removeAll { p in
            p.t += dt
            p.noeud.position.x += p.v.dx * CGFloat(dt)
            p.noeud.position.y += p.v.dy * CGFloat(dt)
            p.noeud.zRotation = atan2(p.v.dy, p.v.dx) + .pi / 2
            let q = p.noeud.position
            if phase == .jeu, intouchable <= 0, hypot(q.x - coeur.x, q.y - coeur.y) < p.rayon + rayonCoeur {
                vies -= 1
                pertesBombe += 1
                if robot { print(String(format: "touché à %.1f s : x %.0f vx %.0f · bombe %.0f,%.0f v %.0f,%.0f · ouverture %.2f", temps, x, vx, q.x, q.y, p.v.dx, p.v.dy, ouverture)) }
                intouchable = 2
                eclat(coeur, rouge)
                p.noeud.removeFromParent()
                if vies <= 0 { perdre() }
                return true
            }
            if q.y < sol - 30 {
                // ratée : elle brûle le fond d'écran là où elle tombe
                bruler(q)
                p.noeud.removeFromParent()
                return true
            }
            if q.x < -50 || q.x > size.width + 50 { p.noeud.removeFromParent(); return true }
            return false
        }
    }

    private func bruler(_ p: CGPoint) {
        guard let i = papier.indiceSous(p) else { return }
        let (c, r) = papier.colonneRangee(i)
        for (dc, dr) in [(0, 0), (1, 0), (-1, 0), (0, 1)] where Bool.random() || (dc == 0 && dr == 0) {
            if let j = papier.indice(c + dc, r + dr) { papier.manger(j) }
        }
        eclat(p, NSColor(srgbRed: 1, green: 0.6, blue: 0.2, alpha: 1))
    }

    // MARK: Toi : bouger, tirer

    private func piloter(_ dt: Double) {
        var voulu: CGFloat = 0
        var tire = touches.contains(49)
        if robot {
            // la démo : il vise l'envahisseur le plus proche (ou le gouffre ouvert), et esquive ce qui tombe sur lui
            var cible = bureau.encoche.midX
            // une position est dangereuse si une bombe y arrive dans la seconde
            let dangereux = { (xc: CGFloat) -> Bool in
                self.projectiles.contains { p in
                    guard p.v.dy < 0 else { return false }
                    let t = (p.noeud.position.y - self.sol) / -p.v.dy
                    return t > 0 && t < 1.3 && abs(p.noeud.position.x + p.v.dx * t - xc) < 55
                }
            }
            if let f = formation, ouverture < 0.5 {
                // en avance : là où il sera quand le tir arrivera ; le plus proche dont la colonne est libre
                let visees = f.membres.filter(\.vivant).map { m -> CGFloat in
                    m.noeud.position.x + f.vitesseX * (m.noeud.position.y - sol) / 2200
                }.sorted { abs($0 - x) < abs($1 - x) }
                cible = visees.first(where: { !dangereux($0) }) ?? visees.first ?? cible
            }
            // là où chaque bombe arrivera à sa hauteur, et quand : il fuit celles qui tombent sur lui bientôt
            var fuite: CGFloat = 0
            for p in projectiles where p.v.dy < 0 {
                let t = (p.noeud.position.y - sol) / -p.v.dy
                guard t > 0, t < 1.1 else { continue }
                let arrivee = p.noeud.position.x + p.v.dx * t
                let dx = x - arrivee
                if abs(dx) < 60 { fuite += (dx >= 0 ? 1 : -1) * (60 - abs(dx)) / 60 }
            }
            voulu = max(-1, min(1, fuite != 0 ? fuite * 3 : (cible - x) / 50))
            // il freine devant une bombe qui tombe sur son chemin
            let devant = projectiles.contains { p in
                guard p.v.dy < 0 else { return false }
                let t = (p.noeud.position.y - self.sol) / -p.v.dy
                let ou = p.noeud.position.x + p.v.dx * t
                let d = (ou - self.x) * (voulu >= 0 ? 1 : -1)
                return t > 0 && t < 0.6 && d > -20 && d < 30 + abs(self.vx) * CGFloat(t)
            }
            if devant, fuite == 0 { voulu = 0 }
            tire = phase == .jeu && !robotSansTir && abs(cible - x) < 30
        } else {
            if touches.contains(123) { voulu -= 1 }
            if touches.contains(124) { voulu += 1 }
        }
        vx += (voulu * 1150 - vx) * CGFloat(min(1, dt * 14))
        x = max(20, min(size.width - 30, x + vx * CGFloat(dt)))
        vaisseau.position = CGPoint(x: x, y: sol)
        vaisseau.zRotation = -vx / 1150 * 0.22
        vaisseau.alpha = intouchable > 0 ? (Int(temps * 16) % 2 == 0 ? 0.25 : 1) : 1
        vaisseau.isHidden = phase == .perdu && aspiration > 0.85
        rechargement -= dt
        // deux tirs à l'écran au plus, comme dans Space Invaders : un tir raté se paie
        if tire, rechargement <= 0, phase == .jeu, lasers.count < 2 {
            rechargement = 0.12
            let l = SKShapeNode(rect: CGRect(x: -1.5, y: 0, width: 3, height: 22), cornerRadius: 1.5)
            l.fillColor = cyan
            l.strokeColor = cyan.withAlphaComponent(0.4)
            l.glowWidth = 3
            l.position = CGPoint(x: x, y: sol + 2)
            l.setScale(min(1.4, k))
            l.zPosition = 28
            addChild(l)
            lasers.append(l)
        }
    }

    private func tirs(_ dt: Double) {
        let g = gouffreRect()
        lasers.removeAll { l in
            l.position.y += CGFloat(dt) * 2200
            let pointe = CGPoint(x: l.position.x, y: l.position.y + 22 * min(1.4, k))
            if let f = formation, let m = f.touche(pointe) {
                eclat(m.noeud.position, .white)
                f.tuer(m)
                score += 10 + 2 * vague
                l.removeFromParent(); return true
            }
            // dans le gouffre ouvert : elle se referme net, sa rafale s'arrête
            if phase == .jeu, ouverture > 0.35, g.contains(pointe) {
                score += 50
                eclat(pointe, rouge)
                secousse = 0.25
                if temps < ouverteJusqua { annoncer("Dans le mille · +50") }
                ouverteJusqua = temps
                l.removeFromParent(); return true
            }
            // sur l'encoche fermée (ou dans la barre des menus) : le tir s'y perd
            if pointe.y > bureau.encoche.minY {
                if abs(pointe.x - bureau.encoche.midX) < largeur / 2 { eclat(CGPoint(x: pointe.x, y: bureau.encoche.minY), .white) }
                l.removeFromParent(); return true
            }
            return false
        }
    }

    private func eclat(_ p: CGPoint, _ couleur: NSColor) {
        let n = SKShapeNode(circleOfRadius: 5)
        n.strokeColor = couleur
        n.lineWidth = 2
        n.fillColor = .clear
        n.position = p
        n.zPosition = 29
        addChild(n)
        eclats.append((n, 0))
    }

    // MARK: Fin et reprise

    /// Perdu : elle aspire ton fond d'écran, rangée après rangée, du haut vers le bas ; les pixels filent dans l'encoche
    /// (elle, elle ne change pas de taille).
    private func aspirer(_ dt: Double) {
        aspiration = min(1, aspiration + CGFloat(dt / 2.4))
        let jusqua = Int(CGFloat(papier.rangees) * (1 - aspiration))
        let cible = CGPoint(x: bureau.encoche.midX, y: bureau.encoche.midY)
        for r in stride(from: papier.rangees - 1, through: max(0, jusqua), by: -1) {
            for c in 0..<papier.colonnes {
                guard let i = papier.indice(c, r), papier.present[i] else { continue }
                papier.manger(i)
                // un pixel sur quatre part en vol, les autres s'éteignent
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

    private func perdre() {
        guard phase == .jeu else { return }
        phase = .perdu
        finDepuis = 0
        formation?.vider()
        formation = nil
        nettoyer = true
        annonce.isHidden = true
        let nouveau = score > record
        if nouveau { record = score; UserDefaults.standard.set(score, forKey: "record") }
        ecrire(titre, "Avalé")
        ecrire(sousTitre, (nouveau ? "Nouveau record · " : "") + "\(score) points · vague \(vague) · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
    }

    func recommencer() {
        guard phase == .perdu, finDepuis > 1 else { return }
        for i in 0..<papier.total { papier.rendre(i) }
        for l in lasers { l.removeFromParent() }
        lasers = []
        differes = []
        phase = .arrivee
        temps = 0
        aspiration = 0
        for (n, _, _) in aspires { n.removeFromParent() }
        aspires = []
        ouverture = 0
        ouverteJusqua = 0
        vague = 0
        avantVague = 1.6
        prochainBaillement = 7
        vies = 3
        score = 0
        titre.isHidden = true
        sousTitre.isHidden = true
    }

    /// Pour la capture : où en est la partie.
    var resume: String {
        "phase \(phase) · \(Int(temps)) s · vague \(vague) · rejetons \(formation?.vivants ?? 0)/\(formation?.total ?? 0) · vies \(vies) (bombes \(pertesBombe), Dock \(pertesDock)) · score \(score) · fond \(Int(papier.reste * 100)) %"
    }

    // MARK: Dessin

    /// Le gouffre ouvert, sous la barre des menus (là où il faut tirer).
    private func gouffreRect() -> CGRect {
        let w = min(largeur * 0.9, 240 * k) * ouverture
        let h = 64 * k * ouverture
        return CGRect(x: bouche.x - w / 2, y: bureau.encoche.minY - h, width: w, height: h + 2)
    }

    private func dessinerEncoche() {
        let n = bureau.encoche
        let tremble = secousse > 0 ? CGFloat.random(in: -3...3) : 0
        let w = largeur * apparition
        let r = min(10, n.height * 0.35)
        let haut = size.height + 3
        // l'encoche : un rectangle noir aux coins bas arrondis, accroché en haut, qui s'élargit
        let p = CGMutablePath()
        let x0 = n.midX - w / 2 + tremble, x1 = n.midX + w / 2 + tremble
        p.move(to: CGPoint(x: x0, y: haut))
        p.addLine(to: CGPoint(x: x0, y: n.minY + r))
        p.addQuadCurve(to: CGPoint(x: x0 + r, y: n.minY), control: CGPoint(x: x0, y: n.minY))
        p.addLine(to: CGPoint(x: x1 - r, y: n.minY))
        p.addQuadCurve(to: CGPoint(x: x1, y: n.minY + r), control: CGPoint(x: x1, y: n.minY))
        p.addLine(to: CGPoint(x: x1, y: haut))
        p.closeSubpath()
        encoche.path = w > 1 ? p : nil
        // ouverte : un gouffre qui pend sous elle, au fond rougeoyant
        let g = gouffreRect()
        if g.width > 2, g.height > 2 {
            let gp = CGMutablePath()
            gp.move(to: CGPoint(x: g.minX - 10, y: n.minY + 2))
            gp.addCurve(to: CGPoint(x: g.midX, y: g.minY), control1: CGPoint(x: g.minX, y: g.minY + g.height * 0.3),
                        control2: CGPoint(x: g.minX + g.width * 0.2, y: g.minY))
            gp.addCurve(to: CGPoint(x: g.maxX + 10, y: n.minY + 2), control1: CGPoint(x: g.maxX - g.width * 0.2, y: g.minY),
                        control2: CGPoint(x: g.maxX, y: g.minY + g.height * 0.3))
            gp.closeSubpath()
            gouffre.path = gp
            lueur.path = CGPath(ellipseIn: g.insetBy(dx: g.width * 0.18, dy: g.height * 0.12).offsetBy(dx: 0, dy: g.height * 0.08),
                                transform: nil)
            lueur.alpha = ouverture * CGFloat(0.75 + 0.25 * sin(temps * 9))
        } else {
            gouffre.path = nil
            lueur.alpha = 0
        }
    }

    private func ecrireTout() {
        let enJeu = phase != .perdu
        for (n, v) in vieNoeuds.enumerated() { v.isHidden = n >= vies || !enJeu }
        ecrire(infos, vague > 0 ? "Vague \(vague)" : "")
        infos.isHidden = !enJeu
        ecrire(scoreLabel, "\(score) · record \(max(record, score))")
        scoreLabel.isHidden = !enJeu
        annonce.position = CGPoint(x: bureau.encoche.midX, y: bureau.encoche.minY - 110 * min(1.4, k))
        aide.alpha = CGFloat(max(0, min(1, (9 - temps) / 1.5)))
        aide.isHidden = robot || !enJeu
    }
}
