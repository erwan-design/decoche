import AppKit
import SpriteKit

/// Tout ce qui se passe par-dessus le bureau, dans la fenêtre transparente au-dessus de la barre des menus : le monstre
/// accroché à l'encoche, sa langue, les pixels qui s'envolent, ton curseur-vaisseau, les tirs, les notifications.
/// Les mouvements sont calculés à la main (`avancer`), pas avec des SKAction : la capture peut rejouer la partie.
final class SceneJeu: SKScene {
    enum Phase { case arrivee, jeu, gagne, perdu }

    let bureau: Bureau
    let papier: ScenePapier
    var touches: Set<UInt16> = []
    /// Capture et démo : le vaisseau joue seul.
    var robot = false
    /// Capture : le robot ne tire pas (pour voir le vide s'étendre).
    var robotSansTir = false
    /// Le monstre à l'échelle de l'écran : un MacBook = 1, un grand écran jusqu'à 2,2.
    private let k: CGFloat
    var enPause = false { didSet { pauseLabel.isHidden = !enPause } }
    private(set) var phase = Phase.arrivee
    private var temps: Double = 0
    private var dernier: TimeInterval = 0

    // MARK: Le monstre
    private let corps = SKShapeNode()
    private let yeux = [SKShapeNode(circleOfRadius: 1), SKShapeNode(circleOfRadius: 1)]
    private let pupilles = [SKShapeNode(circleOfRadius: 1), SKShapeNode(circleOfRadius: 1)]
    private let gueule = SKShapeNode()
    private let langue = SKShapeNode()
    /// 0 → 1 : elle coule hors de l'encoche ; l'encoche fabriquée s'ouvre d'abord (`encocheOuverte`).
    private var sortie: CGFloat = 0
    private var encocheOuverte: CGFloat
    private var croissance: CGFloat = 0
    private var pv: Double = 100
    private var blesse: Double = 0
    private var ouverture: CGFloat = 0
    /// Secondes entre deux bouchées (de plus en plus courtes).
    private var faim: Double = 1.6
    private var prochaineBouchee: Double = 1.2
    private struct Coup {
        var cibles: [Int]
        var bout: CGPoint
        var t: Double = 0
        var saisi = false
    }
    private var coup: Coup?
    private var manges: [Int] = []

    // MARK: Toi
    private let vaisseau = SKShapeNode()
    private var x: CGFloat = 0
    private var vx: CGFloat = 0
    private var rechargement: Double = 0
    private var vies = 3
    private var intouchable: Double = 0
    private var lasers: [SKShapeNode] = []

    private final class Notif {
        let noeud: SKNode
        var v: CGVector
        var balayee: Double = -1
        init(_ n: SKNode, _ v: CGVector) { noeud = n; self.v = v }
    }
    private var notifs: [Notif] = []
    private var prochaineNotif: Double = 5

    private final class Volant {
        let noeud: SKSpriteNode
        let indice: Int
        var depart: CGPoint
        var arrivee: CGPoint
        var t: Double = 0
        let duree: Double
        var versElle: Bool
        init(_ n: SKSpriteNode, _ i: Int, _ a: CGPoint, _ b: CGPoint, _ d: Double, versElle: Bool) {
            noeud = n; indice = i; depart = a; arrivee = b; duree = d; self.versElle = versElle
        }
    }
    private var volants: [Volant] = []
    /// Un tir qui ricoche ou qui touche : un petit anneau qui s'ouvre.
    private var eclats: [(SKShapeNode, Double)] = []

    // MARK: Ce qu'on lit
    private let vieNoeuds = [SKShapeNode(), SKShapeNode(), SKShapeNode()]
    private let resteLabel = SKLabelNode()
    private let barreFond = SKShapeNode()
    private let barrePV = SKShapeNode()
    private let titre = SKLabelNode()
    private let sousTitre = SKLabelNode()
    private let aide = SKLabelNode()
    private let pauseLabel = SKLabelNode()
    private var finDepuis: Double = 0

    private let rose = NSColor(srgbRed: 1, green: 0.44, blue: 0.52, alpha: 1)
    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)
    private let cyan = NSColor(srgbRed: 0.35, green: 0.95, blue: 1, alpha: 1)

    init(bureau: Bureau, papier: ScenePapier) {
        self.bureau = bureau
        self.papier = papier
        encocheOuverte = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        super.init(size: bureau.taille)
        backgroundColor = .clear
        scaleMode = .resizeFill
        x = size.width / 2
        construire()
    }

    required init?(coder: NSCoder) { fatalError() }

    private var sol: CGFloat { bureau.hautDock > 8 ? bureau.hautDock + 18 : 46 }

    // MARK: Construction

    private func construire() {
        corps.fillColor = .black
        corps.strokeColor = .clear
        corps.zPosition = 10
        addChild(corps)
        langue.strokeColor = rose
        langue.lineWidth = 9 * k
        langue.lineCap = .round
        langue.zPosition = 9
        addChild(langue)
        for (o, p) in zip(yeux, pupilles) {
            o.fillColor = .white; o.strokeColor = .clear; o.zPosition = 11
            p.fillColor = .black; p.strokeColor = .clear; p.zPosition = 12
            addChild(o); addChild(p)
        }
        gueule.fillColor = rouge
        gueule.strokeColor = .clear
        gueule.zPosition = 11
        addChild(gueule)

        // le curseur de la souris, devenu vaisseau : il tire par sa pointe
        let fleche = CGMutablePath()
        let contour: [(CGFloat, CGFloat)] = [(0, 0), (0, -17), (4, -13), (7, -20), (9.4, -19), (6.4, -12.2), (12, -12.2)]
        let pts = contour.map { CGPoint(x: $0.0 * 2, y: $0.1 * 2) }
        fleche.addLines(between: pts)
        fleche.closeSubpath()
        vaisseau.path = fleche
        vaisseau.fillColor = .white
        vaisseau.strokeColor = .black
        vaisseau.lineWidth = 2.2
        vaisseau.lineJoin = .round
        vaisseau.zPosition = 30
        vaisseau.setScale(min(1.4, k))
        addChild(vaisseau)

        for (k, v) in vieNoeuds.enumerated() {
            v.path = fleche
            v.setScale(0.45)
            v.fillColor = .white
            v.strokeColor = .black
            v.lineWidth = 3
            v.position = CGPoint(x: 26 + CGFloat(k) * 16, y: sol - 4)
            v.zPosition = 40
            addChild(v)
        }
        etiquette(resteLabel, 13, .semibold)
        resteLabel.horizontalAlignmentMode = .left
        resteLabel.position = CGPoint(x: 80, y: sol - 22)
        addChild(resteLabel)

        barreFond.fillColor = NSColor.black.withAlphaComponent(0.35)
        barreFond.strokeColor = NSColor.white.withAlphaComponent(0.5)
        barreFond.zPosition = 20
        barrePV.fillColor = rouge
        barrePV.strokeColor = .clear
        barrePV.zPosition = 21
        addChild(barreFond); addChild(barrePV)

        etiquette(titre, 72, .black)
        titre.position = CGPoint(x: size.width / 2, y: size.height * 0.52)
        etiquette(sousTitre, 18, .medium)
        sousTitre.position = CGPoint(x: size.width / 2, y: size.height * 0.52 - 40)
        etiquette(aide, 14, .semibold)
        aide.position = CGPoint(x: size.width / 2, y: sol + 70)
        aide.text = "← →  bouger     espace  tirer     échap  quitter"
        etiquette(pauseLabel, 15, .semibold)
        pauseLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.4)
        pauseLabel.text = "Pause · reviens sur GULP pour reprendre"
        pauseLabel.isHidden = true
        for l in [titre, sousTitre, aide, pauseLabel] { addChild(l) }
        titre.isHidden = true
        sousTitre.isHidden = true
    }

    /// Un texte lisible sur n'importe quel fond : blanc, avec une ombre.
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
        l.text = texte
        (l.childNode(withName: "ombre") as? SKLabelNode)?.text = texte
        (l.childNode(withName: "ombre") as? SKLabelNode)?.horizontalAlignmentMode = l.horizontalAlignmentMode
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
        blesse = max(0, blesse - dt)
        intouchable = max(0, intouchable - dt)
        switch phase {
        case .arrivee:
            // l'encoche fabriquée s'ouvre, puis elle coule
            encocheOuverte = min(1, encocheOuverte + CGFloat(dt / 0.5))
            if encocheOuverte >= 1 { sortie = min(1, sortie + CGFloat(dt / 1.6)) }
            if sortie >= 1 { phase = .jeu }
        case .jeu:
            mordre(dt)
            lancerNotifs(dt)
        case .gagne:
            finDepuis += dt
            sortie = max(0, sortie - CGFloat(dt / 1.4))
            if !bureau.vraie, sortie <= 0 { encocheOuverte = max(0, encocheOuverte - CGFloat(dt / 0.5)) }
            // elle recrache tout : le fond se recompose
            for _ in 0..<max(4, papier.total / 120) { recracher(1, rapide: true) }
        case .perdu:
            finDepuis += dt
            // elle engloutit le reste, du haut vers le bas
            engloutir(dt)
        }
        piloter(dt)
        tirs(dt)
        notifsTombent(dt)
        volantsVolent(dt)
        eclats = eclats.compactMap { (n, t) in
            let t2 = t + dt
            n.setScale(1 + CGFloat(t2) * 6)
            n.alpha = CGFloat(max(0, 1 - t2 / 0.25))
            if t2 > 0.25 { n.removeFromParent(); return nil }
            return (n, t2)
        }
        dessinerMonstre()
        dessinerInfos()
    }

    // MARK: Elle mange

    private var gueuleCentre: CGPoint {
        let (_, _, g, _) = geometrie()
        return g
    }

    private func mordre(_ dt: Double) {
        if var c = coup {
            c.t += dt
            let tir = 0.17, retour = 0.22
            if !c.saisi, c.t >= tir {
                // elle attrape : les pixels quittent le fond et filent avec la langue
                c.saisi = true
                for i in c.cibles where papier.present[i] {
                    papier.manger(i)
                    manges.append(i)
                    envoler(i, versElle: true, duree: retour + Double.random(in: 0.05...0.18))
                }
                croissance = min(240, croissance + CGFloat(c.cibles.count) * 0.035)
            }
            coup = c
            ouverture += (1 - ouverture) * CGFloat(min(1, dt * 14))
            if c.t >= tir + retour {
                coup = nil
                prochaineBouchee = faim * Double.random(in: 0.6...1.25)
                faim = max(0.45, faim * 0.99)
                if papier.reste < 0.4 { perdre() }
            }
            return
        }
        ouverture += (0 - ouverture) * CGFloat(min(1, dt * 8))
        prochaineBouchee -= dt
        guard prochaineBouchee <= 0 else { return }
        let cibles = choisirBouchee()
        guard let premiere = cibles.first else { return }
        coup = Coup(cibles: cibles, bout: papier.centre(premiere))
    }

    /// Un paquet de pixels voisins : d'abord autour du vide qu'elle a déjà fait (le trou s'étend), parfois n'importe
    /// où, de plus en plus gros.
    private func choisirBouchee() -> [Int] {
        var centre: Int?
        if !manges.isEmpty, Double.random(in: 0...1) < 0.7 {
            for _ in 0..<30 {
                let j = manges.randomElement()!
                let (c, r) = papier.colonneRangee(j)
                if let k = papier.indice(c + Int.random(in: -1...1), r + Int.random(in: -1...1)), papier.present[k] {
                    centre = k
                    break
                }
            }
        }
        if centre == nil, manges.isEmpty {
            // la première bouchée : juste sous elle
            let p = CGPoint(x: bureau.encoche.midX + CGFloat.random(in: -160...160),
                            y: size.height - bureau.barreMenus - CGFloat.random(in: 10...140))
            centre = papier.indiceSous(p)
        }
        if centre == nil {
            for _ in 0..<60 {
                let k = Int.random(in: 0..<papier.total)
                if papier.present[k] { centre = k; break }
            }
        }
        guard let centre else { return [] }
        // de plus en plus gros : un pixel et ses voisins, puis des paquets
        let rayon = temps < 30 ? 1 : (temps < 75 ? 2 : 3)
        let (c0, r0) = papier.colonneRangee(centre)
        var res = [centre]
        for dr in -rayon...rayon {
            for dc in -rayon...rayon where dr != 0 || dc != 0 {
                guard dc * dc + dr * dr <= rayon * rayon + 1, Double.random(in: 0...1) < 0.85,
                      let k = papier.indice(c0 + dc, r0 + dr), papier.present[k] else { continue }
                res.append(k)
            }
        }
        return res
    }

    private func envoler(_ i: Int, versElle: Bool, duree: Double) {
        let modele = papier.tuiles[i]
        let n = SKSpriteNode(texture: modele.texture, size: modele.size)
        n.zPosition = versElle ? 8 : 7
        let tuile = papier.centre(i)
        let a = versElle ? tuile : gueuleCentre
        let b = versElle ? gueuleCentre : tuile
        n.position = a
        addChild(n)
        volants.append(Volant(n, i, a, b, duree, versElle: versElle))
    }

    private func volantsVolent(_ dt: Double) {
        volants.removeAll { v in
            v.t += dt
            let u = min(1, v.t / v.duree)
            if v.versElle {
                // aspiré : il accélère et rapetisse en entrant dans la gueule
                let e = CGFloat(u * u)
                v.arrivee = gueuleCentre
                v.noeud.position = CGPoint(x: v.depart.x + (v.arrivee.x - v.depart.x) * e,
                                           y: v.depart.y + (v.arrivee.y - v.depart.y) * e)
                v.noeud.setScale(1 - 0.75 * e)
                v.noeud.zRotation = CGFloat(u) * 2
            } else {
                // recraché : il part en cloche et se repose à sa place
                let e = CGFloat(1 - pow(1 - u, 3))
                let haut = min(160, abs(v.arrivee.x - v.depart.x) * 0.25 + 40)
                v.noeud.position = CGPoint(x: v.depart.x + (v.arrivee.x - v.depart.x) * e,
                                           y: v.depart.y + (v.arrivee.y - v.depart.y) * e + haut * sin(.pi * CGFloat(u)))
                v.noeud.setScale(0.5 + 0.5 * e)
                v.noeud.zRotation = CGFloat(1 - u) * 3
            }
            guard u >= 1 else { return false }
            if !v.versElle { papier.rendre(v.indice) }
            v.noeud.removeFromParent()
            return true
        }
    }

    /// Touchée, elle recrache des pixels : ils retournent à leur place.
    private func recracher(_ n: Int, rapide: Bool = false) {
        for _ in 0..<n {
            guard !manges.isEmpty else { return }
            let i = manges.remove(at: Int.random(in: 0..<manges.count))
            guard !papier.present[i], !volants.contains(where: { $0.indice == i && !$0.versElle }) else { continue }
            envoler(i, versElle: false, duree: rapide ? Double.random(in: 0.35...0.7) : Double.random(in: 0.45...0.8))
        }
    }

    private func engloutir(_ dt: Double) {
        sortie = min(1.3, sortie + CGFloat(dt * 0.4))
        let parImage = max(30, papier.total / 70)
        var n = 0
        // du haut vers le bas : la première rangée encore là
        for r in stride(from: papier.rangees - 1, through: 0, by: -1) where n < parImage {
            for c in 0..<papier.colonnes where n < parImage {
                guard let i = papier.indice(c, r), papier.present[i] else { continue }
                papier.manger(i)
                manges.append(i)
                if Int.random(in: 0..<6) == 0 { envoler(i, versElle: true, duree: 0.5) }
                n += 1
            }
        }
    }

    // MARK: Les notifications qu'elle te lance

    private func lancerNotifs(_ dt: Double) {
        prochaineNotif -= dt
        guard prochaineNotif <= 0 else { return }
        prochaineNotif = max(1.1, 4.2 - temps * 0.025) * Double.random(in: 0.7...1.3)
        let n = fabriquerNotif()
        let depart = gueuleCentre
        n.position = depart
        n.setScale(0.2)
        addChild(n)
        let vers = (x - depart.x) * 0.32
        notifs.append(Notif(n, CGVector(dx: vers, dy: -CGFloat(min(430, 190 + temps * 1.6)))))
    }

    private func fabriquerNotif() -> SKNode {
        let modeles: [(String, String, NSColor)] = [
            ("Messages", "99+ messages non lus", NSColor(srgbRed: 0.2, green: 0.78, blue: 0.35, alpha: 1)),
            ("Mail", "Tu as 12 nouveaux e-mails", NSColor(srgbRed: 0.12, green: 0.5, blue: 0.95, alpha: 1)),
            ("Calendrier", "Réunion dans 5 minutes", NSColor(srgbRed: 1, green: 0.3, blue: 0.24, alpha: 1)),
            ("Rappels", "Ne rate pas ça !", NSColor(srgbRed: 1, green: 0.58, blue: 0, alpha: 1)),
            ("Temps d'écran", "Ta moyenne est en hausse", NSColor(srgbRed: 0.35, green: 0.34, blue: 0.84, alpha: 1)),
            ("Batterie", "Il reste 5 %", NSColor(srgbRed: 0.2, green: 0.78, blue: 0.35, alpha: 1)),
        ]
        let (app, texte, couleur) = modeles.randomElement()!
        let w: CGFloat = 300, h: CGFloat = 64
        let racine = SKNode()
        racine.zPosition = 25
        let fond = SKShapeNode(rect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: 16)
        fond.fillColor = NSColor(white: 0.97, alpha: 0.94)
        fond.strokeColor = NSColor.black.withAlphaComponent(0.12)
        fond.lineWidth = 1
        racine.addChild(fond)
        let icone = SKShapeNode(rect: CGRect(x: -w / 2 + 12, y: -17, width: 34, height: 34), cornerRadius: 8)
        icone.fillColor = couleur
        icone.strokeColor = .clear
        racine.addChild(icone)
        let t = SKLabelNode(text: app)
        t.fontName = NSFont.systemFont(ofSize: 13, weight: .bold).fontName
        t.fontSize = 13
        t.fontColor = .black
        t.horizontalAlignmentMode = .left
        t.position = CGPoint(x: -w / 2 + 56, y: 4)
        racine.addChild(t)
        let c = SKLabelNode(text: texte)
        c.fontName = NSFont.systemFont(ofSize: 12.5, weight: .regular).fontName
        c.fontSize = 12.5
        c.fontColor = NSColor(white: 0.25, alpha: 1)
        c.horizontalAlignmentMode = .left
        c.position = CGPoint(x: -w / 2 + 56, y: -14)
        racine.addChild(c)
        let m = SKLabelNode(text: "maintenant")
        m.fontName = NSFont.systemFont(ofSize: 11, weight: .regular).fontName
        m.fontSize = 11
        m.fontColor = NSColor(white: 0.5, alpha: 1)
        m.horizontalAlignmentMode = .right
        m.position = CGPoint(x: w / 2 - 12, y: 4)
        racine.addChild(m)
        return racine
    }

    private func notifsTombent(_ dt: Double) {
        let coque = CGRect(x: x - 4, y: sol - 40 * min(1.4, k), width: 26 * min(1.4, k), height: 42 * min(1.4, k))
        notifs.removeAll { n in
            if n.balayee >= 0 {
                // balayée comme on chasse une notification : vers la droite, et elle s'efface
                n.balayee += dt
                n.noeud.position.x += CGFloat(dt) * 1800
                n.noeud.alpha = CGFloat(max(0, 1 - n.balayee / 0.25))
                if n.balayee > 0.25 { n.noeud.removeFromParent(); return true }
                return false
            }
            n.noeud.setScale(min(1, n.noeud.xScale + CGFloat(dt) * 3.5))
            n.noeud.position.x += n.v.dx * CGFloat(dt)
            n.noeud.position.y += n.v.dy * CGFloat(dt)
            n.noeud.zRotation = 0.04 * sin(CGFloat(temps * 3) + n.noeud.position.x * 0.01)
            let r = CGRect(x: n.noeud.position.x - 150, y: n.noeud.position.y - 32, width: 300, height: 64)
            if phase == .jeu, intouchable <= 0, r.intersects(coque) {
                vies -= 1
                intouchable = 1.6
                n.balayee = 0
                if vies <= 0 { perdre() }
                return false
            }
            if n.noeud.position.y < sol - 120 { n.noeud.removeFromParent(); return true }
            return false
        }
    }

    // MARK: Toi : bouger, tirer

    private func piloter(_ dt: Double) {
        var voulu: CGFloat = 0
        var tire = touches.contains(49)
        if robot {
            // la démo : il se tient sous elle, esquive ce qui tombe sur lui, et tire sans arrêt
            var cible = bureau.encoche.midX + CGFloat(sin(temps * 0.8)) * 60
            if let c = coup { cible = boutDeLangue(c).x }
            if let n = notifs.first(where: { $0.balayee < 0 && abs($0.noeud.position.x - x) < 170 && $0.noeud.position.y < sol + 320 }) {
                cible = n.noeud.position.x > x ? x - 260 : x + 260
            }
            voulu = max(-1, min(1, (cible - x) / 40))
            tire = phase == .jeu && !robotSansTir && (coup != nil || ouverture > 0.4)
        } else {
            if touches.contains(123) { voulu -= 1 }
            if touches.contains(124) { voulu += 1 }
        }
        vx += (voulu * 1150 - vx) * CGFloat(min(1, dt * 14))
        x = max(20, min(size.width - 30, x + vx * CGFloat(dt)))
        vaisseau.position = CGPoint(x: x, y: sol)
        // un peu penché dans le sens de la course, comme un vrai vaisseau
        vaisseau.zRotation = -vx / 1150 * 0.22
        vaisseau.alpha = intouchable > 0 ? (Int(temps * 16) % 2 == 0 ? 0.25 : 1) : 1
        vaisseau.isHidden = phase == .perdu && finDepuis > 0.8
        rechargement -= dt
        if tire, rechargement <= 0, phase == .jeu {
            rechargement = 0.13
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
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        lasers.removeAll { l in
            l.position.y += CGFloat(dt) * 1700
            let pointe = CGPoint(x: l.position.x, y: l.position.y + 22)
            // une notification : balayée
            if let n = notifs.first(where: { $0.balayee < 0 &&
                CGRect(x: $0.noeud.position.x - 150, y: $0.noeud.position.y - 32, width: 300, height: 64).contains(pointe) }) {
                n.balayee = 0
                l.removeFromParent(); return true
            }
            // la langue : coupée, elle lâche ce qu'elle tenait
            if let c = coup, distance(pointe, gueuleCentre, boutDeLangue(c)) < 12 {
                couperLangue()
                l.removeFromParent(); return true
            }
            // elle : sa peau noire est blindée, le tir ricoche ; gueule ouverte (quand elle mord), elle est touchée
            // et recrache
            if phase == .jeu, pointe.y >= bas + 4, abs(pointe.x - cx) < demi * 0.95 {
                if ouverture > 0.4 {
                    pv -= 3
                    blesse = 0.12
                    recracher(6)
                    eclat(pointe, rouge)
                    if pv <= 0 { gagner() }
                } else {
                    eclat(pointe, .white)
                }
                l.removeFromParent(); return true
            }
            if l.position.y > size.height { l.removeFromParent(); return true }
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

    /// Pour la capture : où en est la partie.
    var resume: String {
        "phase \(phase) · \(Int(temps)) s · vies \(vies) · elle \(Int(max(0, pv))) PV · fond \(Int(papier.reste * 100)) %"
    }

    private func couperLangue() {
        guard let c = coup else { return }
        coup = nil
        blesse = 0.2
        pv -= 5
        eclat(boutDeLangue(c), rose)
        if pv <= 0 { gagner() }
        prochaineBouchee = 0.8
        // ce qu'elle emportait retombe à sa place
        for v in volants where v.versElle && c.cibles.contains(v.indice) {
            v.versElle = false
            v.depart = v.noeud.position
            v.arrivee = papier.centre(v.indice)
            v.t = 0
            manges.removeAll { $0 == v.indice }
        }
    }

    private func boutDeLangue(_ c: Coup) -> CGPoint {
        let tir = 0.17, retour = 0.22
        let g = gueuleCentre
        let u: CGFloat = c.t < tir ? CGFloat(c.t / tir) : CGFloat(max(0, 1 - (c.t - tir) / retour))
        let e = 1 - pow(1 - u, 2)
        return CGPoint(x: g.x + (c.bout.x - g.x) * e, y: g.y + (c.bout.y - g.y) * e)
    }

    private func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let ab = CGPoint(x: b.x - a.x, y: b.y - a.y)
        let l2 = ab.x * ab.x + ab.y * ab.y
        guard l2 > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / l2))
        return hypot(p.x - (a.x + ab.x * t), p.y - (a.y + ab.y * t))
    }

    // MARK: Fins

    private func gagner() {
        guard phase == .jeu else { return }
        phase = .gagne
        finDepuis = 0
        coup = nil
        ecrire(titre, "Bureau sauvé")
        ecrire(sousTitre, "En \(Int(temps / 60)) min \(String(format: "%02d", Int(temps) % 60)) · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
    }

    private func perdre() {
        guard phase == .jeu else { return }
        phase = .perdu
        finDepuis = 0
        coup = nil
        ecrire(titre, "Englouti")
        ecrire(sousTitre, "Elle a mangé ton bureau · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
    }

    func recommencer() {
        guard phase == .gagne || phase == .perdu, finDepuis > 1 else { return }
        for i in 0..<papier.total { papier.rendre(i) }
        for v in volants { v.noeud.removeFromParent() }
        for n in notifs { n.noeud.removeFromParent() }
        for l in lasers { l.removeFromParent() }
        volants = []; notifs = []; lasers = []; manges = []
        phase = .arrivee
        temps = 0
        sortie = 0
        encocheOuverte = bureau.vraie ? 1 : 0
        croissance = 0
        pv = 100
        faim = 1.6
        prochaineBouchee = 1.2
        prochaineNotif = 5
        vies = 3
        titre.isHidden = true
        sousTitre.isHidden = true
    }

    // MARK: Dessin

    /// Sa forme : l'encoche, et sous elle une goutte noire qui pend ; le bas de la goutte, la gueule, la demi-largeur.
    private func geometrie() -> (CGPath, CGFloat, CGPoint, CGFloat) {
        let n = bureau.encoche
        let haut = size.height + 3
        let cx = n.midX + (blesse > 0 ? CGFloat.random(in: -4...4) : 0)
        let w = n.width * encocheOuverte
        let x0 = cx - w / 2, x1 = cx + w / 2
        let yN = n.minY
        let r = min(10, n.height * 0.35) * encocheOuverte
        let respire = CGFloat(sin(temps * 2.6)) * 3
        let hb = max(0, (38 + croissance) * k * sortie + (sortie > 0.2 ? respire : 0))
        let demi = max(n.width * 0.32 + croissance * 0.4, 30) * k * min(1, sortie * 1.4)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: haut))
        if hb < 2 || demi < 2 {
            p.addLine(to: CGPoint(x: x0, y: yN + r))
            p.addQuadCurve(to: CGPoint(x: x0 + r, y: yN), control: CGPoint(x: x0, y: yN))
            p.addLine(to: CGPoint(x: x1 - r, y: yN))
            p.addQuadCurve(to: CGPoint(x: x1, y: yN + r), control: CGPoint(x: x1, y: yN))
        } else {
            p.addLine(to: CGPoint(x: x0, y: yN + r))
            p.addCurve(to: CGPoint(x: cx - demi, y: yN - hb * 0.5),
                       control1: CGPoint(x: x0, y: yN - hb * 0.1), control2: CGPoint(x: cx - demi, y: yN - hb * 0.16))
            p.addCurve(to: CGPoint(x: cx, y: yN - hb),
                       control1: CGPoint(x: cx - demi, y: yN - hb * 0.86), control2: CGPoint(x: cx - demi * 0.55, y: yN - hb))
            p.addCurve(to: CGPoint(x: cx + demi, y: yN - hb * 0.5),
                       control1: CGPoint(x: cx + demi * 0.55, y: yN - hb), control2: CGPoint(x: cx + demi, y: yN - hb * 0.86))
            p.addCurve(to: CGPoint(x: x1, y: yN + r),
                       control1: CGPoint(x: cx + demi, y: yN - hb * 0.16), control2: CGPoint(x: x1, y: yN - hb * 0.1))
        }
        p.addLine(to: CGPoint(x: x1, y: haut))
        p.closeSubpath()
        let bas = yN - hb
        let gueule = CGPoint(x: cx, y: yN - hb * 0.74)
        return (p, bas, gueule, demi)
    }

    private func dessinerMonstre() {
        let (path, bas, g, demi) = geometrie()
        corps.path = path
        corps.fillColor = blesse > 0 ? NSColor(white: 0.18, alpha: 1) : .black
        let n = bureau.encoche
        let hb = n.minY - bas
        let visible = hb > 26
        // ses yeux suivent ton curseur
        let k = min(1.6, 1 + croissance / 260) * self.k
        for (s, (o, p)) in zip([-1.0, 1.0], zip(yeux, pupilles)) {
            let centre = CGPoint(x: n.midX + CGFloat(s) * demi * 0.38, y: n.minY - hb * 0.38)
            let rayon = 6.5 * k
            o.path = CGPath(ellipseIn: CGRect(x: -rayon, y: -rayon, width: 2 * rayon, height: 2 * rayon), transform: nil)
            o.position = centre
            o.isHidden = !visible
            let vers = CGPoint(x: x - centre.x, y: sol - centre.y)
            let l = max(1, hypot(vers.x, vers.y))
            p.path = CGPath(ellipseIn: CGRect(x: -3 * k, y: -3 * k, width: 6 * k, height: 6 * k), transform: nil)
            p.position = CGPoint(x: centre.x + vers.x / l * rayon * 0.45, y: centre.y + vers.y / l * rayon * 0.45)
            p.isHidden = !visible
        }
        let lw = (12 + 22 * ouverture) * k, lh = (2.5 + 16 * ouverture) * k
        gueule.path = CGPath(ellipseIn: CGRect(x: g.x - lw / 2, y: g.y - lh / 2, width: lw, height: lh), transform: nil)
        gueule.isHidden = !visible
        if let c = coup {
            let bout = boutDeLangue(c)
            let l = CGMutablePath()
            l.move(to: g)
            // une langue qui ploie un peu
            let milieu = CGPoint(x: (g.x + bout.x) / 2, y: (g.y + bout.y) / 2 + 30)
            l.addQuadCurve(to: bout, control: milieu)
            langue.path = l
            langue.isHidden = false
        } else {
            langue.isHidden = true
        }
    }

    private func dessinerInfos() {
        let jeu = phase == .jeu
        for (k, v) in vieNoeuds.enumerated() { v.isHidden = k >= vies || !(jeu || phase == .arrivee) }
        ecrire(resteLabel, "Bureau \(Int((papier.reste * 100).rounded())) %")
        resteLabel.isHidden = !(jeu || phase == .arrivee)
        let (_, bas, _, _) = geometrie()
        let w: CGFloat = 140
        let r = CGRect(x: bureau.encoche.midX - w / 2, y: bas - 22, width: w, height: 6)
        barreFond.path = CGPath(roundedRect: r, cornerWidth: 3, cornerHeight: 3, transform: nil)
        barrePV.path = CGPath(roundedRect: CGRect(x: r.minX, y: r.minY, width: w * CGFloat(max(0, pv) / 100), height: 6),
                              cornerWidth: 3, cornerHeight: 3, transform: nil)
        barreFond.isHidden = !jeu
        barrePV.isHidden = !jeu
        aide.alpha = CGFloat(max(0, min(1, (9 - temps) / 1.5)))
        aide.isHidden = robot || !(jeu || phase == .arrivee)
        if phase == .perdu {
            titre.fontColor = .white
        }
    }
}

