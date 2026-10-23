import AppKit
import SpriteKit

/// GULP · Bureau : un combat contre le monstre de l'encoche, sur ton vrai bureau.
///
/// Brief d'Erwan (23/10) : un jeu simple et ludique dans l'environnement macOS ; derrière l'encoche, un monstre qui a
/// fusionné avec elle et se défend ; nous, le détruire ; flèches et espace ; le héros se construit avec la tête Finder.
/// Ses retours, partie après partie : rester dessous et tirer sans arrêt faussait tout ; le Dock, c'est ma base ; qu'il
/// lance les apps en courbe, pour que ↑ (sauter) et ↓ (se baisser) servent ; l'encoche d'un MacBook n'a pas de pixels :
/// rien ne s'y dessine ; les courbes, « c'est hard des fois » : plutôt des apps qui sortent du Dock et glissent dessus ;
/// les tirs doivent casser les apps lancées ; ramasser des choses, c'est aussi changer d'arme.
///
/// Game design :
/// - Le Dock est ta base : tu ne te déplaces que dessus (← →), tu sautes (↑), tu te baisses (↓), tu tires (espace).
/// - Ton canon chauffe (la tête Finder rougit) : surchauffe, plus de tir un instant. Tes tirs cassent ses apps (les
///   grosses en deux coups) : chaque tir dépensé sur une app n'est pas sur lui.
/// - Il te balance tes apps, d'en haut : en cloche, elles retombent où tu es (décale-toi, ou casse-les) ; puis une
///   pluie ; furieux, le rayon de ses yeux balaie le Dock.
/// - Et ton Dock se retourne contre toi (idée d'Erwan, à la place des courbes) : une app du Dock tremble, noircit,
///   ouvre ses yeux à lui ; elle sort du Dock et glisse vers toi, au ras du Dock (saute, ou retombe-lui dessus pour
///   l'écraser) ou à hauteur de tête (baisse-toi), sa route en pointillé. Elle part d'une place loin de toi. Jamais
///   deux à la fois (sauf le doublé : du même côté, une basse puis une haute) ; tant qu'elle arrive, il n'enchaîne rien
///   à sa première colère, ensuite seulement une app en cloche.
/// - Il se défend : il sort pour attaquer, puis se cache (ses yeux guettent juste sous l'encoche) ; trop touché, il
///   rentre plus tôt. Trois colères.
/// - Une app de ton Dock rebondit parfois, avec une pastille rouge (comme quand elle réclame ton attention) : passe
///   dessus. La pastille dit ce qu'elle donne : une arme (éventail, curseurs chercheurs, projecteur, roue multicolore
///   qui le fait ramer) ou un membre de rechange. La même arme ramassée deux fois monte d'un niveau.
/// - Tes vies se voient sur ton héros : un coup, un membre perdu.
final class SceneJeu: SKScene {
    enum Phase { case montage, eveil, combat, gagne, perdu }
    private enum Etat { case cache, sort, dehors, rentre }

    let bureau: Bureau
    let papier: ScenePapier
    var touches: Set<UInt16> = []
    var robot = false
    var enPause = false { didSet { pauseLabel.isHidden = !enPause } }
    private(set) var phase = Phase.montage
    private var temps: Double = 0
    private var phaseDepuis: Double = 0
    private var dernier: TimeInterval = 0
    private let k: CGFloat
    private let ks: CGFloat

    // MARK: Le Dock, ta base
    private let dockMin: CGFloat
    private let dockMax: CGFloat
    private let pasDock: CGFloat
    private let nombreDock: Int

    // MARK: Le héros
    private let heros: Heros
    private var hx: CGFloat = 0
    private var hy: CGFloat = 0
    private var hvx: CGFloat = 0
    private var hvy: CGFloat = 0
    private var auSol = true
    private var accroupi: CGFloat = 0
    private var marche: CGFloat = 0
    private var intouchable: Double = 0
    private var rechargement: Double = 0
    private var chaleur: CGFloat = 0
    private var surchauffe: Double = 0
    // MARK: Les armes (ramassées sur le Dock)
    private enum Arme { case laser, eventail, curseurs, projecteur, roue }
    private var arme = Arme.laser
    private var niveau = 1
    private var armeJusqua: Double = 0
    private var armeDuree: Double = 1
    private var charges = 0
    private var chargesMax = 1
    private let faisceau = SKShapeNode()
    private let jauge = SKShapeNode()
    private let texCurseur = SceneJeu.curseur()
    private let texRoue = SceneJeu.roue()
    private enum SorteTir { case laser, curseur, roue }
    private final class Tir {
        let noeud: SKNode
        var v: CGVector
        let degats: Double
        let sorte: SorteTir
        var t: Double = 0
        init(_ n: SKNode, _ v: CGVector, _ d: Double, _ s: SorteTir) { noeud = n; self.v = v; degats = d; sorte = s }
    }
    private var tirs: [Tir] = []
    private var departs: [Heros.Partie: CGPoint] = [:]
    private final class Tombe {
        let noeud: SKSpriteNode
        var v: CGVector
        var spin: CGFloat
        var t: Double = 0
        init(_ n: SKSpriteNode, _ v: CGVector, _ s: CGFloat) { noeud = n; self.v = v; spin = s }
    }
    private var tombes: [Tombe] = []

    // MARK: Le monstre
    private let corps = SKShapeNode()
    private let yeux = [SKShapeNode(), SKShapeNode()]
    private let pupilles = [SKShapeNode(), SKShapeNode()]
    private let gueule = SKShapeNode()
    private let barreFond = SKShapeNode()
    private let barrePV = SKShapeNode()
    private var etat = Etat.cache
    private var etatDepuis: Double = 0
    private var dureeEtat: Double = 1.5
    private var sortie: CGFloat = 0
    private var guet: CGFloat = 0
    private var apparition: CGFloat
    private static let pvMax: Double = 330
    private var pv = SceneJeu.pvMax
    private var blesse: Double = 0
    private var coupsCetteSortie = 0
    private var avantAttaque: Double = 0.4
    private var ouverture: CGFloat = 0
    private var colere: Int { pv > SceneJeu.pvMax * 0.66 ? 1 : (pv > SceneJeu.pvMax * 0.33 ? 2 : 3) }
    private var colereAvant = 1
    private var rayonCharge: Double = 0
    private var gele: Double = 0
    private let roueTete = SKSpriteNode()
    private var rayonX: CGFloat?
    private var rayonSens: CGFloat = 1
    private let rayon = SKShapeNode()
    private var icones: [SKTexture] = []

    private enum Genre { case cloche, rasant, haut, pluie }
    private final class Projectile {
        let noeud: SKSpriteNode
        let genre: Genre
        var v: CGVector
        let rayon: CGFloat
        var rebonds = 0
        var t: Double = 0
        let spin: CGFloat
        var vie: Int
        var casse: Double?
        // sortie du Dock : sa place dans le Dock (`depart`), l'annonce (`attente`, sa route en pointillé `trace`), le bond
        // jusqu'à sa hauteur (`cote`), puis elle glisse dans le sens `sens`
        var depart = CGPoint.zero
        var cote = CGPoint.zero
        var sens: CGFloat = 1
        var attente: Double = 0
        var trace: SKShapeNode?
        var retour = false
        init(_ n: SKSpriteNode, _ g: Genre, _ v: CGVector, _ r: CGFloat, _ s: CGFloat, vie: Int) {
            noeud = n; genre = g; self.v = v; rayon = r; spin = s; self.vie = vie
        }
    }
    private var projectiles: [Projectile] = []

    private enum Contenu { case membre, arme(Arme) }
    private final class Bonus {
        let noeud: SKSpriteNode
        let x: CGFloat
        let contenu: Contenu
        var t: Double = 0
        init(_ n: SKSpriteNode, _ x: CGFloat, _ c: Contenu) { noeud = n; self.x = x; contenu = c }
    }
    private var bonus: Bonus?
    private var avantBonus: Double = 9
    private var eclats: [(SKShapeNode, Double)] = []
    private var differes: [(Double, () -> Void)] = []

    // MARK: Ce qu'on lit
    private let titre = SKLabelNode()
    private let sousTitre = SKLabelNode()
    private let aide = SKLabelNode()
    private let pauseLabel = SKLabelNode()
    private let bulle = SKLabelNode()
    private var bulleJusqua: Double = 0

    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)
    private let cyan = NSColor(srgbRed: 0.35, green: 0.95, blue: 1, alpha: 1)
    private let or = NSColor(srgbRed: 1, green: 0.8, blue: 0.25, alpha: 1)

    init(bureau: Bureau, papier: ScenePapier) {
        self.bureau = bureau
        self.papier = papier
        apparition = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        ks = min(1.5, k)
        heros = Heros(echelle: ks * 1.3)
        // le Dock (à peu près : le Finder, tes apps, le séparateur, les téléchargements, la corbeille)
        let reglages = UserDefaults(suiteName: "com.apple.dock")
        let tuile = CGFloat(reglages?.double(forKey: "tilesize") ?? 0)
        pasDock = (tuile > 0 ? tuile : 56) * 1.12
        nombreDock = Heros.iconesDuDock().count + 4
        let largeur = bureau.hautDock > 8 ? min(bureau.taille.width - 40, CGFloat(nombreDock) * pasDock) : bureau.taille.width - 40
        dockMin = bureau.taille.width / 2 - largeur / 2
        dockMax = bureau.taille.width / 2 + largeur / 2
        super.init(size: bureau.taille)
        backgroundColor = .clear
        scaleMode = .resizeFill
        icones = Heros.iconesDuDock().map { SKTexture(cgImage: Heros.image($0.1, 112)) }
        construire()
        commencer()
    }

    required init?(coder: NSCoder) { fatalError() }

    private var sol: CGFloat { bureau.hautDock > 8 ? bureau.hautDock : 0 }
    private var g: CGFloat { 2600 * ks }
    private var hauteurHeros: CGFloat { heros.hauteur * (1 - 0.42 * accroupi) }

    // MARK: Construction

    private func construire() {
        corps.fillColor = .black
        corps.strokeColor = .clear
        corps.zPosition = 10
        addChild(corps)
        for (o, p) in zip(yeux, pupilles) {
            o.fillColor = .white; o.strokeColor = .clear; o.zPosition = 11
            p.fillColor = .black; p.strokeColor = .clear; p.zPosition = 12
            addChild(o); addChild(p)
        }
        gueule.fillColor = rouge
        gueule.strokeColor = .clear
        gueule.zPosition = 11
        addChild(gueule)
        rayon.strokeColor = rouge
        rayon.lineWidth = 5
        rayon.glowWidth = 6
        rayon.zPosition = 24
        addChild(rayon)
        faisceau.fillColor = .white
        faisceau.strokeColor = cyan
        faisceau.lineWidth = 3
        faisceau.glowWidth = 10
        faisceau.zPosition = 27
        addChild(faisceau)
        jauge.strokeColor = .clear
        jauge.zPosition = 31
        addChild(jauge)
        roueTete.texture = texRoue
        roueTete.size = CGSize(width: 34 * ks, height: 34 * ks)
        roueTete.zPosition = 13
        roueTete.isHidden = true
        addChild(roueTete)
        barreFond.fillColor = NSColor.black.withAlphaComponent(0.4)
        barreFond.strokeColor = NSColor.white.withAlphaComponent(0.6)
        barreFond.zPosition = 20
        barrePV.fillColor = rouge
        barrePV.strokeColor = .clear
        barrePV.zPosition = 21
        addChild(barreFond); addChild(barrePV)
        heros.racine.zPosition = 30
        addChild(heros.racine)
        etiquette(titre, 64, .black)
        titre.position = CGPoint(x: size.width / 2, y: size.height * 0.55)
        etiquette(sousTitre, 18, .medium)
        sousTitre.position = CGPoint(x: size.width / 2, y: size.height * 0.55 - 40)
        etiquette(aide, 18, .bold)
        aide.text = "← →  bouger     ↑  sauter     ↓  se baisser     espace  tirer"
        aide.position = CGPoint(x: size.width / 2, y: sol + heros.hauteur + 90 * ks)
        etiquette(pauseLabel, 15, .semibold)
        pauseLabel.text = "Pause · reviens sur GULP pour reprendre"
        pauseLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.45)
        pauseLabel.isHidden = true
        etiquette(bulle, 16, .heavy)
        bulle.isHidden = true
        for l in [titre, sousTitre, aide, pauseLabel, bulle] { addChild(l) }
        titre.isHidden = true
        sousTitre.isHidden = true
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

    /// Un mot au-dessus de la tête (un bonus ramassé, la surchauffe).
    private func dire(_ t: String, _ couleur: NSColor = .white, pendant d: Double = 1.2) {
        ecrire(bulle, t)
        bulle.fontColor = couleur
        bulle.isHidden = false
        bulleJusqua = temps + d
    }

    private func xDock(_ rang: Int) -> CGFloat { dockMin + (CGFloat(rang) + 0.5) * pasDock }

    /// Le héros sort du Dock en pièces : la tête de la place du Finder, le corps des places de tes apps.
    private func commencer() {
        hx = size.width / 2
        hy = sol
        heros.racine.position = CGPoint(x: hx, y: hy)
        for p in Heros.Partie.allCases {
            departs[p] = CGPoint(x: xDock(p == .tete ? 0 : p.rawValue) - hx, y: max(8, sol * 0.5) - hy)
            heros.morceaux[p]?.position = departs[p]!
            heros.morceaux[p]?.alpha = 0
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
        phaseDepuis += dt
        blesse = max(0, blesse - dt)
        intouchable = max(0, intouchable - dt)
        differes = differes.compactMap { (t, f) in
            let t2 = t - dt
            if t2 <= 0 { f(); return nil }
            return (t2, f)
        }
        switch phase {
        case .montage:
            monter()
            if !bureau.vraie { apparition = min(1, apparition + CGFloat(dt / 0.6)) }
            if phaseDepuis > 2.1 { changer(.eveil) }
        case .eveil:
            heros.poser(marche: 0, enLAir: false, accroupi: 0)
            // il ouvre les yeux sous l'encoche, puis il sort
            guet = min(1, guet + CGFloat(dt / 0.4))
            if phaseDepuis > 0.9 { sortie = min(1, sortie + CGFloat(dt / 0.6)) }
            if phaseDepuis > 1.7 { changer(.combat); etat = .dehors; etatDepuis = 0; dureeEtat = 2.6 }
        case .combat:
            piloter(dt)
            monstre(dt)
            bonusDuDock(dt)
        case .gagne:
            sortie = max(0, sortie - CGFloat(dt / 1.4))
            guet = max(0, guet - CGFloat(dt))
            piloter(dt)
        case .perdu:
            sortie = min(1, sortie + CGFloat(dt / 0.5))
            ouverture += (1 - ouverture) * CGFloat(min(1, dt * 6))
        }
        tirer(dt)
        projectilesVolent(dt)
        membresTombent(dt)
        eclats = eclats.compactMap { (n, t) in
            let t2 = t + dt
            n.setScale(1 + CGFloat(t2) * 6)
            n.alpha = CGFloat(max(0, 1 - t2 / 0.3))
            if t2 > 0.3 { n.removeFromParent(); return nil }
            return (n, t2)
        }
        dessinerMonstre()
        aide.alpha = phase == .combat ? CGFloat(max(0, min(1, (8 - phaseDepuis) / 1.5))) : 0
        bulle.position = CGPoint(x: hx, y: hy + heros.hauteur + 30 * ks)
        if temps > bulleJusqua { bulle.isHidden = true }
    }

    private func changer(_ p: Phase) { phase = p; phaseDepuis = 0 }
    private func differer(_ t: Double, _ f: @escaping () -> Void) { differes.append((t, f)) }

    // MARK: Le montage du héros

    private func monter() {
        let ordre: [Heros.Partie] = [.tete, .torse, .brasG, .brasD, .jambeG, .jambeD]
        for (i, p) in ordre.enumerated() {
            guard let n = heros.morceaux[p], let a = departs[p] else { continue }
            let debut = 0.15 + Double(i) * 0.2
            let u = max(0, min(1, (phaseDepuis - debut) / 0.55))
            let (b, angle) = heros.place(p, marche: 0, enLAir: false)
            // il jaillit du Dock en cloche et se pose avec un petit rebond
            let e = CGFloat(1 - pow(1 - u, 3))
            let cloche = sin(CGFloat(u) * .pi) * 120 * ks
            n.position = CGPoint(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e + cloche)
            let rebond = u >= 1 ? 1 : 0.4 + 0.6 * e + 0.15 * sin(CGFloat(u) * .pi * 1.5)
            n.setScale(rebond)
            n.alpha = u > 0 ? 1 : 0
            n.zRotation = angle + CGFloat(1 - u) * (i % 2 == 0 ? 4 : -4)
        }
    }

    // MARK: Le héros : bouger, sauter, se baisser, tirer

    private func piloter(_ dt: Double) {
        var voulu: CGFloat = 0
        var saute = touches.contains(126)
        var baisse = touches.contains(125)
        var tire = touches.contains(49)
        if robot { (voulu, saute, baisse, tire) = pilote() }
        else {
            if touches.contains(123) { voulu -= 1 }
            if touches.contains(124) { voulu += 1 }
        }
        if phase != .combat { saute = false; baisse = false; tire = false }
        accroupi += ((baisse && auSol ? 1 : 0) - accroupi) * CGFloat(min(1, dt * 16))
        let vitesse = 560 * ks * (1 - 0.65 * accroupi)
        hvx += (voulu * vitesse - hvx) * CGFloat(min(1, dt * 12))
        // le Dock est ta base : tu n'en sors pas
        hx = max(dockMin + 24 * ks, min(dockMax - 24 * ks, hx + hvx * CGFloat(dt)))
        if auSol, saute, accroupi < 0.3 { hvy = 1000 * ks; auSol = false }
        if !auSol {
            hvy -= g * CGFloat(dt)
            hy += hvy * CGFloat(dt)
            if hy <= sol { hy = sol; hvy = 0; auSol = true }
        }
        if auSol, abs(hvx) > 40 { marche += CGFloat(dt) * 14 * (hvx > 0 ? 1 : -1) }
        heros.racine.position = CGPoint(x: hx, y: hy)
        heros.racine.xScale = hvx < -30 ? -1 : (hvx > 30 ? 1 : heros.racine.xScale)
        heros.poser(marche: marche, enLAir: !auSol, accroupi: accroupi)
        heros.racine.alpha = intouchable > 0 ? (Int(temps * 16) % 2 == 0 ? 0.3 : 1) : 1
        feu(tire, dt)
    }

    /// Le tir, selon l'arme en main. Le laser (et son éventail) chauffe ; les armes ramassées s'épuisent.
    private func feu(_ tire: Bool, _ dt: Double) {
        if arme != .laser, arme == .roue ? charges <= 0 : temps > armeJusqua {
            arme = .laser
            niveau = 1
        }
        surchauffe = max(0, surchauffe - dt)
        chaleur = max(0, chaleur - CGFloat(dt) * 0.42)
        heros.chauffer(surchauffe > 0 ? 1 : chaleur)
        rechargement -= dt
        let tete = CGPoint(x: hx, y: hy + heros.sommet(accroupi: accroupi))
        projecteur(tire && arme == .projecteur && phase == .combat, depuis: tete, dt)
        dessinerJauge()
        guard tire, arme != .projecteur, rechargement <= 0, surchauffe <= 0, tirs.count < 14 else { return }
        switch arme {
        case .laser, .eventail:
            rechargement = 0.14
            // l'éventail : 3, 5, puis 7 tirs
            let n = arme == .eventail ? 1 + 2 * niveau : 1
            for i in 0..<n {
                let a = n == 1 ? 0 : (CGFloat(i) / CGFloat(n - 1) - 0.5) * (0.36 + 0.12 * CGFloat(niveau))
                let l = SKShapeNode(rect: CGRect(x: -2, y: 0, width: 4, height: 26 * ks), cornerRadius: 2)
                l.fillColor = cyan
                l.strokeColor = cyan.withAlphaComponent(0.4)
                l.glowWidth = 3
                l.position = tete
                l.zRotation = -a
                l.zPosition = 28
                addChild(l)
                tirs.append(Tir(l, CGVector(dx: sin(a) * 1900, dy: cos(a) * 1900), 1, .laser))
            }
            chaleur += 0.12
            if chaleur >= 1 {
                chaleur = 1
                surchauffe = 1.3
                dire("Surchauffe !", rouge)
            }
        case .curseurs:
            // des pointeurs du Mac qui vont le chercher (ou, caché, les apps au-dessus de toi) : 2, 3, puis 4
            rechargement = 0.24
            let n = 1 + niveau
            for i in 0..<n {
                let a = (CGFloat(i) / CGFloat(n - 1) - 0.5) * 1.3
                let c = SKSpriteNode(texture: texCurseur, size: CGSize(width: 18 * ks, height: 29 * ks))
                c.position = tete
                c.zPosition = 28
                addChild(c)
                tirs.append(Tir(c, CGVector(dx: sin(a) * 1250, dy: cos(a) * 1250), 1, .curseur))
            }
        case .roue:
            // la roue multicolore : s'il la prend, il rame (figé dehors, il ne lance rien)
            rechargement = 0.45
            charges -= 1
            let r = SKSpriteNode(texture: texRoue, size: CGSize(width: 40 * ks, height: 40 * ks))
            r.position = tete
            r.zPosition = 28
            addChild(r)
            tirs.append(Tir(r, CGVector(dx: 0, dy: 1050), 4, .roue))
        case .projecteur:
            break
        }
    }

    /// Le projecteur : tant qu'espace est enfoncé, un rayon continu, qui casse tout ce qu'il traverse.
    private func projecteur(_ allume: Bool, depuis tete: CGPoint, _ dt: Double) {
        guard allume else { faisceau.path = nil; return }
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        let w = (8 + 5 * CGFloat(niveau)) * ks * CGFloat(1 + 0.15 * sin(temps * 50))
        let dessous = abs(hx - cx) < demi * 0.95
        let haut = dessous ? bas + 2 : size.height - bureau.barreMenus
        faisceau.path = CGPath(roundedRect: CGRect(x: hx - w / 2, y: tete.y, width: w, height: max(w, haut - tete.y)),
                               cornerWidth: w / 2, cornerHeight: w / 2, transform: nil)
        if dessous, sortie > 0.6 {
            pv -= (5 + 2.5 * Double(niveau)) * dt
            blesse = 0.1
            if Int(temps * 14) != Int((temps - dt) * 14) { eclat(CGPoint(x: hx, y: bas), rouge) }
            if pv <= 0 { gagner(); return }
        }
        for p in projectiles where p.casse == nil && p.t < 5.6 && abs(p.noeud.position.x - hx) < w / 2 + p.rayon
            && p.noeud.position.y > tete.y && p.noeud.position.y < haut {
            casser(p)
        }
    }

    /// Une app touchée par tes tirs : elle éclate.
    private func casser(_ p: Projectile) {
        p.casse = 0
        eclat(p.noeud.position, .white)
    }

    /// Sous ses pieds, ce qu'il reste de l'arme ramassée.
    private func dessinerJauge() {
        guard arme != .laser, phase == .combat else { jauge.path = nil; return }
        let reste = arme == .roue ? CGFloat(charges) / CGFloat(max(1, chargesMax))
            : CGFloat(max(0, (armeJusqua - temps) / armeDuree))
        let w = 70 * ks, h = 5 * ks
        jauge.path = CGPath(roundedRect: CGRect(x: hx - w / 2, y: hy - 12 * ks, width: max(h, w * reste), height: h),
                            cornerWidth: h / 2, cornerHeight: h / 2, transform: nil)
        jauge.fillColor = arme == .roue ? or : (arme == .curseurs ? .white : cyan)
    }

    /// La démo et la capture : il esquive (saute ce qui glisse au ras du Dock, se baisse sous ce qui glisse haut, se décale), ramasse les
    /// bonus, se place sous le monstre quand il sort, casse ce qui lui tombe dessus, et tire sans surchauffer.
    private func pilote() -> (CGFloat, Bool, Bool, Bool) {
        let cx = bureau.encoche.midX
        var cible = cx + CGFloat(sin(temps * 0.7)) * 120
        if let b = bonus { cible = b.x }
        var saute = false, baisse = false, fuite: CGFloat = 0, menace = false
        for p in projectiles where p.casse == nil {
            let pos = p.noeud.position
            switch p.genre {
            case .rasant, .haut:
                guard (hx - pos.x) * p.sens > -30 * ks else { break }
                let arrivee = max(0, p.attente + 0.3 - p.t) + max(0, abs(hx - pos.x) - 50 * ks) / vitesseGlisse
                if p.genre == .rasant, arrivee < 0.26 { saute = true }
                if p.genre == .haut, arrivee < 0.5 { baisse = true }
            case .cloche, .pluie:
                let t = max(0.05, (pos.y - sol) / max(60, -p.v.dy))
                let ou = pos.x + p.v.dx * t
                if t < 1.0, abs(hx - ou) < 110 * ks { fuite += (hx >= ou ? 1 : -1) }
                if abs(pos.x - hx) < 70 * ks, pos.y > hy + heros.hauteur { menace = true }
            }
        }
        if fuite != 0 { cible = hx + fuite * 300 }
        if baisse { cible = hx }
        if let rx = rayonX, abs(rx - hx) < 220 * ks, (rx - hx) * rayonSens < 0 { saute = true }
        let dessous = abs(hx - cx) < 60 * ks
        let tire: Bool
        switch arme {
        case .projecteur: tire = (dessous && sortie > 0.6) || menace
        case .roue: tire = dessous && sortie > 0.8 && gele <= 0
        case .curseurs: tire = sortie > 0.6 || menace
        case .laser, .eventail: tire = (sortie > 0.6 || menace) && chaleur < 0.8
        }
        return (max(-1, min(1, (cible - hx) / 60)), saute, baisse && !saute, tire)
    }

    private func tirer(_ dt: Double) {
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        let visee = CGPoint(x: cx, y: bas + 14 * ks)
        tirs.removeAll { t in
            t.t += dt
            switch t.sorte {
            case .curseur:
                // il va chercher le monstre s'il est dehors, sinon l'app la plus proche au-dessus de lui
                let ici = t.noeud.position
                var cible: CGPoint? = phase == .combat && sortie > 0.6 ? visee : nil
                if cible == nil, phase == .combat {
                    cible = projectiles.filter { $0.casse == nil && $0.noeud.position.y > ici.y }
                        .min { hypot($0.noeud.position.x - ici.x, $0.noeud.position.y - ici.y)
                            < hypot($1.noeud.position.x - ici.x, $1.noeud.position.y - ici.y) }?.noeud.position
                }
                var a = atan2(t.v.dy, t.v.dx)
                if let c = cible {
                    var d = atan2(c.y - ici.y, c.x - ici.x) - a
                    while d > .pi { d -= 2 * .pi }
                    while d < -.pi { d += 2 * .pi }
                    a += max(-7 * CGFloat(dt), min(7 * CGFloat(dt), d))
                    t.v = CGVector(dx: cos(a) * 1250, dy: sin(a) * 1250)
                }
                t.noeud.zRotation = a - SceneJeu.angleCurseur
                if t.t > 2.2 { t.noeud.removeFromParent(); return true }
            case .roue:
                t.noeud.zRotation -= 12 * CGFloat(dt)
            case .laser:
                break
            }
            t.noeud.position.x += t.v.dx * CGFloat(dt)
            t.noeud.position.y += t.v.dy * CGFloat(dt)
            let pointe = t.noeud.position
            // ses apps : tes tirs les cassent (les grosses en deux coups) ; la roue passe au travers
            if phase == .combat {
                for p in projectiles where p.casse == nil && p.t < 5.6
                    && hypot(p.noeud.position.x - pointe.x, p.noeud.position.y - pointe.y) < p.rayon + 10 * ks {
                    p.vie -= t.sorte == .roue ? 9 : 1
                    if p.vie <= 0 { casser(p) } else { p.noeud.colorBlendFactor = 0.85; eclat(pointe, .white) }
                    if t.sorte != .roue { t.noeud.removeFromParent(); return true }
                }
            }
            // le monstre dehors : touché ; caché, le tir s'écrase sous l'encoche
            if phase == .combat, pointe.y >= bas + 4, abs(pointe.x - cx) < demi * 0.95 {
                if sortie > 0.6 {
                    pv -= t.degats
                    blesse = 0.1
                    if gele <= 0 { coupsCetteSortie += 1 }
                    eclat(pointe, t.sorte == .roue ? or : rouge)
                    if t.sorte == .roue { geler() }
                    if pv <= 0 { gagner() }
                } else {
                    eclat(CGPoint(x: pointe.x, y: bas), .white)
                }
                t.noeud.removeFromParent(); return true
            }
            if pointe.y > bureau.encoche.minY || pointe.y < 0 || pointe.x < 0 || pointe.x > size.width {
                t.noeud.removeFromParent(); return true
            }
            return false
        }
    }

    // MARK: Le monstre se défend

    private func monstre(_ dt: Double) {
        etatDepuis += dt
        if colere != colereAvant {
            // une colère de plus : il rugit (il tremble) et se cache aussitôt
            colereAvant = colere
            blesse = 0.5
            etat = .rentre; etatDepuis = 0
            dire(colere == 2 ? "Il s'énerve…" : "Il est furieux !", rouge, pendant: 1.6)
            gele = 0
        }
        if gele > 0 {
            // il rame (la roue multicolore) : figé dehors, il ne lance rien
            gele -= dt
            etat = .dehors
            sortie = min(1, sortie + CGFloat(dt / 0.2))
            ouverture += (0.1 - ouverture) * CGFloat(min(1, dt * 8))
            etatDepuis = max(0, dureeEtat - 0.9)
            avantAttaque = 0.6
            return
        }
        switch etat {
        case .cache:
            sortie = max(0, sortie - CGFloat(dt / 0.3))
            guet = min(1, guet + CGFloat(dt / 0.3))
            if etatDepuis > dureeEtat { etat = .sort; etatDepuis = 0 }
        case .sort:
            sortie = min(1, sortie + CGFloat(dt / 0.4))
            if sortie >= 1 {
                etat = .dehors; etatDepuis = 0
                dureeEtat = [2.8, 3.2, 3.6][colere - 1]
                coupsCetteSortie = 0
                avantAttaque = 0.35
            }
        case .dehors:
            attaquer(dt)
            // trop touché, il se protège : il rentre plus tôt
            if etatDepuis > dureeEtat || coupsCetteSortie >= 8 + 3 * colere, rayonX == nil, rayonCharge <= 0 {
                etat = .rentre; etatDepuis = 0
            }
        case .rentre:
            sortie = max(0, sortie - CGFloat(dt / 0.35))
            ouverture += (0 - ouverture) * CGFloat(min(1, dt * 8))
            if sortie <= 0 {
                etat = .cache; etatDepuis = 0
                dureeEtat = [1.5, 1.15, 0.85][colere - 1] * Double.random(in: 0.8...1.25)
            }
        }
        rayonAvance(dt)
    }

    private func attaquer(_ dt: Double) {
        avantAttaque -= dt
        ouverture += ((avantAttaque < 0.3 ? 1 : 0.15) - ouverture) * CGFloat(min(1, dt * 10))
        // une app du Dock arrive sur toi : à sa première colère, il attend qu'elle soit passée ; ensuite, il ne peut que
        // te lancer une app en cloche en plus (jamais deux apps du Dock à la fois, jamais le rayon par-dessus)
        let dockOccupe = glissadeArrive
        guard avantAttaque <= 0, rayonX == nil, rayonCharge <= 0, !(dockOccupe && colere == 1) else { return }
        avantAttaque = [1.35, 1.1, 0.9][colere - 1]
        var tirages: [(Int, Double)] = [(0, 3), (1, 2)]
        if colere >= 2 { tirages += [(2, 1.4), (3, 1.2)] }
        if colere >= 3 { tirages += [(4, 1.1)] }
        if dockOccupe { tirages = [(1, 1)] }
        var r = Double.random(in: 0..<tirages.reduce(0) { $0 + $1.1 })
        var choix = 0
        for (c, w) in tirages { r -= w; if r < 0 { choix = c; break } }
        switch choix {
        case 0:
            // une app de ton Dock sort et glisse vers toi : au ras du Dock (saute) ou à hauteur de tête (baisse-toi)
            glissade(Bool.random() ? .rasant : .haut)
        case 1:
            // en cloche, droit sur toi : décale-toi
            for n in 0..<colere {
                differer(Double(n) * 0.2) { [weak self] in
                    guard let self else { return }
                    self.cloche(vers: self.hx + CGFloat.random(in: -120...120) * CGFloat(n))
                }
            }
        case 2:
            // deux apps du Dock, du même côté, une basse puis une haute (ou l'inverse) : saute, puis baisse-toi
            let premiere: Genre = Bool.random() ? .rasant : .haut
            let gauche = glissade(premiere)
            differer(1.1) { [weak self] in self?.glissade(premiere == .rasant ? .haut : .rasant, aGauche: gauche) }
        case 3:
            // une pluie d'icônes autour de toi
            for n in 0..<(5 + 3 * colere) {
                differer(Double(n) * 0.08) { [weak self] in
                    guard let self, self.phase == .combat else { return }
                    let x = max(self.dockMin, min(self.dockMax, self.hx + CGFloat.random(in: -460...460) * self.ks))
                    self.lancer(.pluie, depuis: CGPoint(x: x, y: self.size.height - self.bureau.barreMenus - 10),
                                v: CGVector(dx: CGFloat.random(in: -40...40), dy: -CGFloat.random(in: 120...240) * self.ks),
                                taille: 30 * self.ks)
                }
            }
        default:
            // furieux : ses yeux chargent, puis le rayon balaie le Dock ; il faut le sauter
            rayonCharge = 0.8
            rayonSens = hx > bureau.encoche.midX ? -1 : 1
            avantAttaque = 2.6
        }
    }

    /// Ton Dock se retourne contre toi (idée d'Erwan, à la place des courbes) : une app du Dock tremble, noircit et ouvre
    /// deux yeux (il la possède) ; elle sort du Dock, au ras du Dock (saute, ou écrase-la) ou à hauteur de tête
    /// (baisse-toi), puis glisse vers toi tout le long du Dock, sa route en pointillé. Elle part d'une place loin de toi.
    @discardableResult
    private func glissade(_ genre: Genre, aGauche impose: Bool? = nil) -> Bool {
        guard phase == .combat, !icones.isEmpty else { return false }
        let rangs = Array(1...icones.count)
        let loin = rangs.filter { abs(xDock($0) - hx) > 220 * ks && (impose == nil || (xDock($0) < hx) == impose!) }
        let rang = loin.randomElement() ?? rangs.max { abs(xDock($0) - hx) < abs(xDock($1) - hx) }!
        let taille = 46 * ks
        let place = CGPoint(x: xDock(rang), y: max(taille * 0.5, sol * 0.5))
        let h = genre == .rasant ? sol + taille * 0.5 : sol + heros.hauteur * 0.8
        let p = lancer(genre, depuis: place, v: .zero, taille: taille)
        p.noeud.texture = icones[rang - 1]
        p.noeud.color = .black
        p.vie = 1
        p.depart = place
        p.cote = CGPoint(x: place.x, y: h)
        p.sens = hx > place.x ? 1 : -1
        p.attente = [0.6, 0.5, 0.42][colere - 1]
        // ses yeux : c'est lui, dans ton app
        for s: CGFloat in [-1, 1] {
            let oeil = SKShapeNode(circleOfRadius: taille * 0.1)
            oeil.fillColor = .white
            oeil.strokeColor = .clear
            oeil.position = CGPoint(x: s * taille * 0.17, y: taille * 0.06)
            let pupille = SKShapeNode(circleOfRadius: taille * 0.045)
            pupille.fillColor = .black
            pupille.strokeColor = .clear
            pupille.position = CGPoint(x: p.sens * taille * 0.04, y: 0)
            oeil.addChild(pupille)
            oeil.alpha = 0
            oeil.name = "oeil"
            p.noeud.addChild(oeil)
        }
        let fin = p.sens > 0 ? dockMax + 60 * ks : dockMin - 60 * ks
        let route = CGMutablePath()
        route.move(to: p.cote)
        route.addLine(to: CGPoint(x: fin, y: h))
        let trace = SKShapeNode(path: route.copy(dashingWithPhase: 0, lengths: [10 * ks, 9 * ks]))
        trace.strokeColor = .white
        trace.lineWidth = 3 * ks
        trace.lineCap = .round
        trace.alpha = 0
        trace.zPosition = 25
        addChild(trace)
        p.trace = trace
        return place.x < hx
    }

    /// La vitesse d'une app qui glisse sur le Dock (elle grandit avec sa colère).
    private var vitesseGlisse: CGFloat { (500 + 60 * CGFloat(colere)) * ks }

    /// Une app du Dock qui ne t'a pas encore dépassé.
    private var glissadeArrive: Bool {
        projectiles.contains { p in
            guard p.casse == nil, p.genre == .rasant || p.genre == .haut else { return false }
            return !(p.retour && (p.noeud.position.x - hx) * p.sens > 40 * ks)
        }
    }

    private func cloche(vers cible: CGFloat) {
        guard phase == .combat else { return }
        let (_, _, g0, _) = geometrie()
        let t: CGFloat = 1.15
        let gp = 1300 * ks
        let vx = (max(dockMin, min(dockMax, cible)) - g0.x) / t
        let vy = (sol + 20 * ks - g0.y + 0.5 * gp * t * t) / t
        lancer(.cloche, depuis: g0, v: CGVector(dx: vx, dy: vy), taille: 44 * ks)
    }

    @discardableResult
    private func lancer(_ genre: Genre, depuis p: CGPoint, v: CGVector, taille: CGFloat) -> Projectile {
        let n = SKSpriteNode(texture: icones.randomElement(), size: CGSize(width: taille, height: taille))
        n.position = p
        n.zPosition = 26
        n.color = .white
        addChild(n)
        let proj = Projectile(n, genre, v, taille * 0.42, CGFloat.random(in: -6...6), vie: taille >= 40 * ks ? 2 : 1)
        projectiles.append(proj)
        return proj
    }

    private func projectilesVolent(_ dt: Double) {
        let gp = 1300 * ks
        let corpsHeros = CGRect(x: hx - 22 * ks, y: hy, width: 44 * ks, height: hauteurHeros * 0.95)
        projectiles.removeAll { p in
            p.t += dt
            // cassée par tes tirs : elle éclate
            if let c = p.casse {
                let c2 = c + dt
                p.casse = c2
                p.noeud.setScale(1 + CGFloat(c2) * 3)
                p.noeud.alpha = max(0, 1 - CGFloat(c2 / 0.16))
                p.trace?.alpha = 0
                if c2 > 0.16 { p.noeud.removeFromParent(); p.trace?.removeFromParent(); return true }
                return false
            }
            if p.genre == .cloche || p.genre == .pluie { p.noeud.colorBlendFactor = max(0, p.noeud.colorBlendFactor - CGFloat(dt) * 5) }
            switch p.genre {
            case .rasant, .haut:
                let yeux = p.noeud.children.filter { $0.name == "oeil" }
                if p.t < p.attente {
                    // l'annonce : l'app tremble dans le Dock, noircit, ouvre les yeux ; sa route commence à s'afficher
                    let u = CGFloat(p.t / p.attente)
                    p.noeud.position = CGPoint(x: p.depart.x + sin(CGFloat(p.t) * 55) * 2 * ks, y: p.depart.y)
                    p.noeud.zRotation = sin(CGFloat(p.t) * 40) * 0.12
                    p.noeud.setScale(pasDock / 1.12 / (46 * ks) * (1 + 0.12 * u))
                    p.noeud.colorBlendFactor = 0.55 * min(1, u * 1.6)
                    for o in yeux { o.alpha = min(1, max(0, u * 2 - 0.4)) }
                    p.trace?.alpha = max(0, u - 0.4) * 1.0
                } else if p.t < p.attente + 0.3 {
                    // elle sort du Dock, d'un bond, jusqu'à sa hauteur
                    let u = CGFloat((p.t - p.attente) / 0.3)
                    let e = 1 + 2.2 * pow(u - 1, 3) + 1.2 * pow(u - 1, 2)
                    p.noeud.position = CGPoint(x: p.depart.x, y: p.depart.y + (p.cote.y - p.depart.y) * e)
                    let base = pasDock / 1.12 / (46 * ks)
                    p.noeud.zRotation = 0
                    p.noeud.setScale(base + (1 - base) * min(1, u * 1.5))
                    p.noeud.colorBlendFactor = 0.55
                    for o in yeux { o.alpha = 1 }
                    p.trace?.alpha = 0.6 + 0.25 * sin(u * 6)
                } else {
                    // elle glisse vers toi, tout le long du Dock : au ras du Dock (saute) ou à hauteur de tête (baisse-toi)
                    p.retour = true
                    let w = CGFloat(p.t - p.attente - 0.3)
                    p.noeud.position.x += p.sens * vitesseGlisse * CGFloat(dt)
                    if p.genre == .rasant {
                        p.noeud.position.y = p.cote.y
                        p.noeud.zRotation = -p.sens * 0.1
                    } else {
                        p.noeud.position.y = p.cote.y + sin(w * 9) * 4 * ks
                        p.noeud.zRotation = sin(w * 6) * 0.1
                    }
                    p.trace?.alpha = max(0, (p.trace?.alpha ?? 0) - CGFloat(dt) * 1.1)
                    // au bout du Dock, pouf
                    if (p.sens > 0 && p.noeud.position.x > dockMax + 50 * ks) || (p.sens < 0 && p.noeud.position.x < dockMin - 50 * ks) {
                        p.casse = 0
                        return false
                    }
                    // tu lui retombes dessus : écrasée, et tu rebondis
                    let dessus = p.noeud.position.y + p.noeud.size.height * 0.5
                    if p.genre == .rasant, phase == .combat, !auSol, hvy < 0, abs(hx - p.noeud.position.x) < p.noeud.size.width * 0.62,
                       hy >= p.noeud.position.y, hy <= dessus + 14 * ks {
                        casser(p)
                        hvy = 620 * ks
                        return false
                    }
                }
            case .cloche, .pluie:
                p.v.dy -= gp * CGFloat(dt)
                p.noeud.position.x += p.v.dx * CGFloat(dt)
                p.noeud.position.y += p.v.dy * CGFloat(dt)
                p.noeud.zRotation += p.spin * CGFloat(dt)
                // elle rebondit sur le Dock, deux fois, puis s'efface
                if p.noeud.position.y - p.rayon < sol, p.v.dy < 0 {
                    p.noeud.position.y = sol + p.rayon
                    p.rebonds += 1
                    p.v.dy = -p.v.dy * 0.5
                    p.v.dx *= 0.8
                    if p.rebonds > 2 { p.t = max(p.t, 5.6) }
                }
                if p.t > 5.6 { p.noeud.alpha = max(0, p.noeud.alpha - CGFloat(dt) * 4) }
                if p.t > 6 { p.noeud.removeFromParent(); return true }
            }
            // les apps qui glissent touchent un peu moins large : ce qu'on a sauté de justesse est sauté
            let marge = p.genre == .rasant || p.genre == .haut ? p.rayon * 0.35 : p.rayon * 0.5
            if phase == .combat, p.t < 5.6, corpsHeros.insetBy(dx: -marge, dy: -marge).contains(p.noeud.position) {
                touche(depuis: p.noeud.position)
                eclat(p.noeud.position, rouge)
                p.noeud.removeFromParent()
                p.trace?.removeFromParent()
                return true
            }
            return false
        }
    }

    private func rayonAvance(_ dt: Double) {
        let (_, _, g0, _) = geometrie()
        if rayonCharge > 0 {
            rayonCharge -= dt
            if rayonCharge <= 0 { rayonX = rayonSens > 0 ? dockMin - 40 : dockMax + 40 }
        }
        guard var x = rayonX else { rayon.path = nil; return }
        x += rayonSens * 1150 * ks * CGFloat(dt)
        rayonX = x
        let impact = CGPoint(x: x, y: sol + 6)
        let l = CGMutablePath()
        l.move(to: CGPoint(x: g0.x, y: g0.y + 20 * k))
        l.addLine(to: impact)
        rayon.path = l
        eclat(impact, rouge)
        if phase == .combat, abs(x - hx) < 26 * ks, hy < sol + 46 * ks { touche(depuis: impact) }
        if x < dockMin - 60 || x > dockMax + 60 { rayonX = nil; rayon.path = nil }
    }

    // MARK: Les bonus du Dock

    /// De temps en temps, une app de ton Dock rebondit (comme quand elle réclame ton attention), avec une pastille qui
    /// dit ce qu'elle donne : passe dessus.
    private func bonusDuDock(_ dt: Double) {
        if let b = bonus {
            b.t += dt
            // les rebonds du Dock : de plus en plus bas
            let saut = abs(sin(CGFloat(b.t) * 5.5)) * 46 * ks * CGFloat(max(0.35, 1 - b.t / 9))
            b.noeud.position = CGPoint(x: b.x, y: sol + b.noeud.size.height * 0.5 + saut)
            if abs(hx - b.x) < 44 * ks, hy < sol + 120 * ks {
                ramasser(b.contenu)
                b.noeud.removeFromParent()
                bonus = nil
            } else if b.t > 9 {
                b.noeud.removeFromParent()
                bonus = nil
            }
            return
        }
        avantBonus -= dt
        guard avantBonus <= 0 else { return }
        avantBonus = Double.random(in: 10...15)
        let rang = Int.random(in: 1...max(1, icones.count))
        let x = max(dockMin + 40 * ks, min(dockMax - 40 * ks, xDock(rang)))
        guard abs(x - hx) > 160 * ks else { avantBonus = 1; return }
        // un membre s'il t'en manque (une fois sur deux), sinon une arme
        let contenu: Contenu = heros.manque && Bool.random() ? .membre
            : .arme([Arme.eventail, .curseurs, .projecteur, .roue].randomElement()!)
        let n = SKSpriteNode(texture: icones[(rang - 1) % max(1, icones.count)], size: CGSize(width: 46 * ks, height: 46 * ks))
        n.zPosition = 29
        let halo = SKShapeNode(circleOfRadius: 30 * ks)
        halo.strokeColor = or
        halo.lineWidth = 2.5
        halo.glowWidth = 4
        halo.zPosition = -1
        n.addChild(halo)
        n.addChild(pastille(contenu))
        addChild(n)
        bonus = Bonus(n, x, contenu)
    }

    private func ramasser(_ c: Contenu) {
        switch c {
        case .membre:
            if heros.reparer() != nil {
                dire("Un membre de rechange !", or)
            } else {
                ramasser(.arme(.eventail))
            }
        case .arme(let a):
            // la même arme une deuxième fois : un niveau de plus
            niveau = a == arme ? min(3, niveau + 1) : 1
            charges = a == .roue ? (arme == .roue ? charges + 2 : 3) : 0
            chargesMax = max(1, charges)
            arme = a
            armeDuree = [Arme.eventail: 12, .curseurs: 10, .projecteur: 6][a] ?? 1
            armeJusqua = temps + armeDuree
            chaleur = 0
            surchauffe = 0
            let nom = [Arme.eventail: "Éventail", .curseurs: "Curseurs chercheurs", .projecteur: "Projecteur",
                       .roue: "Roue multicolore"][a] ?? ""
            dire(niveau > 1 ? "\(nom), niveau \(niveau) !" : "\(nom) !", or)
        }
    }

    /// La pastille rouge (comme un badge de notification), avec le dessin de ce que l'app donne.
    private func pastille(_ c: Contenu) -> SKNode {
        let r = 13 * ks
        let rond = SKShapeNode(circleOfRadius: r)
        rond.fillColor = NSColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1)
        rond.strokeColor = .white
        rond.lineWidth = 1.5 * ks
        rond.position = CGPoint(x: 18 * ks, y: 18 * ks)
        rond.zPosition = 2
        let trait = CGMutablePath()
        switch c {
        case .membre:
            trait.move(to: CGPoint(x: -r * 0.5, y: 0)); trait.addLine(to: CGPoint(x: r * 0.5, y: 0))
            trait.move(to: CGPoint(x: 0, y: -r * 0.5)); trait.addLine(to: CGPoint(x: 0, y: r * 0.5))
        case .arme(.eventail):
            for dx: CGFloat in [-0.5, 0, 0.5] {
                trait.move(to: CGPoint(x: 0, y: -r * 0.5)); trait.addLine(to: CGPoint(x: dx * r, y: r * 0.5))
            }
        case .arme(.curseurs):
            let s = SKSpriteNode(texture: texCurseur, size: CGSize(width: r * 0.95, height: r * 1.5))
            s.position = CGPoint(x: r * 0.1, y: 0)
            rond.addChild(s)
        case .arme(.projecteur):
            let b = SKShapeNode(rect: CGRect(x: -r * 0.17, y: -r * 0.6, width: r * 0.34, height: r * 1.2), cornerRadius: r * 0.17)
            b.fillColor = .white
            b.strokeColor = .clear
            rond.addChild(b)
        case .arme(.roue):
            rond.addChild(SKSpriteNode(texture: texRoue, size: CGSize(width: r * 1.35, height: r * 1.35)))
        case .arme(.laser):
            break
        }
        if !trait.isEmpty {
            let s = SKShapeNode(path: trait)
            s.strokeColor = .white
            s.lineWidth = 2.2 * ks
            s.lineCap = .round
            rond.addChild(s)
        }
        return rond
    }

    /// La roue multicolore l'a touché : il rame, figé dehors, sans rien lancer.
    private func geler() {
        gele = 3
        rayonX = nil
        rayonCharge = 0
        rayon.path = nil
        dire("Il rame…", or, pendant: 1.6)
    }

    // MARK: Les coups

    private func touche(depuis p: CGPoint) {
        guard intouchable <= 0, phase == .combat else { return }
        intouchable = 1.4
        guard let (_, n) = heros.perdre() else {
            perdre()
            return
        }
        // le membre perdu tombe, et rebondit sur le Dock
        let monde = heros.racine.convert(n.position, to: self)
        n.removeFromParent()
        n.position = monde
        n.setScale(1)
        n.zPosition = 27
        addChild(n)
        tombes.append(Tombe(n, CGVector(dx: (monde.x < p.x ? -1 : 1) * 260 * ks, dy: 520 * ks), CGFloat.random(in: -8...8)))
    }

    private func membresTombent(_ dt: Double) {
        tombes.removeAll { t in
            t.t += dt
            t.v.dy -= g * CGFloat(dt)
            t.noeud.position.x += t.v.dx * CGFloat(dt)
            t.noeud.position.y += t.v.dy * CGFloat(dt)
            t.noeud.zRotation += t.spin * CGFloat(dt)
            if t.noeud.position.y < sol + 10, t.v.dy < 0 { t.noeud.position.y = sol + 10; t.v.dy = -t.v.dy * 0.4; t.v.dx *= 0.7; t.spin *= 0.6 }
            if t.t > 2.2 { t.noeud.alpha -= CGFloat(dt) * 2 }
            if t.t > 2.7 { t.noeud.removeFromParent(); return true }
            return false
        }
    }

    // MARK: Fins

    private func gagner() {
        changer(.gagne)
        rayonX = nil
        rayonCharge = 0
        bonus?.noeud.removeFromParent()
        bonus = nil
        for p in projectiles { p.noeud.removeFromParent(); p.trace?.removeFromParent() }
        projectiles = []
        faisceau.path = nil
        ecrire(titre, "Encoche libérée")
        ecrire(sousTitre, "En \(Int(temps / 60)) min \(String(format: "%02d", Int(temps) % 60)) · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
        // il recrache tes apps en feu d'artifice
        for n in 0..<10 {
            differer(Double(n) * 0.08) { [weak self] in
                guard let self else { return }
                let (_, _, g0, _) = self.geometrie()
                self.lancer(.pluie, depuis: g0, v: CGVector(dx: CGFloat.random(in: -500...500) * self.ks, dy: CGFloat.random(in: 200...700) * self.ks),
                            taille: 40 * self.ks).t = 1
            }
        }
    }

    private func perdre() {
        changer(.perdu)
        rayonX = nil
        rayonCharge = 0
        ecrire(titre, "Avalé")
        ecrire(sousTitre, "Il ne reste que la tête · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
        // la tête Finder s'envole dans sa gueule
        if let tete = heros.morceaux[.tete] {
            let monde = heros.racine.convert(tete.position, to: self)
            tete.removeFromParent()
            tete.position = monde
            addChild(tete)
            let (_, _, g0, _) = geometrie()
            tete.run(.group([.move(to: g0, duration: 0.9), .scale(to: 0.2, duration: 0.9), .rotate(byAngle: 6, duration: 0.9)]))
            tete.run(.sequence([.wait(forDuration: 0.9), .removeFromParent()]))
        }
    }

    func recommencer() {
        guard (phase == .gagne || phase == .perdu), phaseDepuis > 1 else { return }
        NotificationCenter.default.post(name: .recommencerGulp, object: nil)
    }

    /// Pour la capture : où en est la partie.
    var resume: String {
        let courbes = projectiles.filter { $0.casse == nil && ($0.genre == .rasant || $0.genre == .haut) }.map { p in
            "\(p.genre)·" + (p.t < p.attente ? "annonce" : (p.t < p.attente + 0.3 ? "sort" : "glisse"))
        }
        return "phase \(phase) · \(Int(temps)) s · colère \(colere) · monstre \(Int(max(0, pv))) PV (\(etat)\(gele > 0 ? ", il rame" : "")) · "
            + "héros \(heros.restants.count) membres · arme \(arme)\(niveau > 1 ? " \(niveau)" : "") · Dock \(courbes)" + (bonus.map { " · bonus \($0.contenu)" } ?? "")
    }

    // MARK: Dessin

    /// Sa forme : l'encoche, et sous elle sa tête noire qui pend (toujours la même taille). Caché, il ne laisse dépasser
    /// qu'un liseré sous l'encoche, juste assez pour ses yeux : l'encoche d'un MacBook n'a pas de pixels (Erwan).
    private func geometrie() -> (CGPath, CGFloat, CGPoint, CGFloat) {
        let n = bureau.encoche
        let haut = size.height + 3
        let tremble = blesse > 0 ? CGFloat.random(in: -4...4) : 0
        let cx = n.midX + tremble
        let w = n.width * apparition
        let x0 = cx - w / 2, x1 = cx + w / 2
        let yN = n.minY
        let r = min(10, n.height * 0.35) * apparition
        let respire = CGFloat(sin(temps * 2.6)) * 3 * sortie
        let liseré = 22 * ks * guet
        let hb = max(liseré, 64 * k * sortie + respire)
        let demi = max(n.width * 0.34, 34) * k * min(1, sortie * 1.4) + n.width * 0.32 * (1 - min(1, sortie * 1.4)) * guet
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: haut))
        p.addLine(to: CGPoint(x: x0, y: yN + r))
        if hb < 2 || demi < 2 {
            p.addQuadCurve(to: CGPoint(x: x0 + r, y: yN), control: CGPoint(x: x0, y: yN))
            p.addLine(to: CGPoint(x: x1 - r, y: yN))
            p.addQuadCurve(to: CGPoint(x: x1, y: yN + r), control: CGPoint(x: x1, y: yN))
        } else {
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
        return (p, yN - hb, CGPoint(x: cx, y: yN - hb * 0.72), max(demi, n.width * 0.4))
    }

    private func dessinerMonstre() {
        let (path, bas, g0, demi) = geometrie()
        corps.path = apparition > 0.01 ? path : nil
        corps.fillColor = blesse > 0 && Int(temps * 30) % 2 == 0 ? NSColor(white: 0.25, alpha: 1) : .black
        let n = bureau.encoche
        let hb = n.minY - bas
        // ses yeux : dehors, dans sa tête ; caché, dans le liseré sous l'encoche (jamais dans l'encoche elle-même)
        let dehors = sortie > 0.3
        let rayonOeil = (dehors ? 7.5 : 5) * ks
        let yOeil = dehors ? n.minY - hb * 0.4 : n.minY - hb * 0.5
        let ecart = dehors ? demi * 0.4 : n.width * 0.2
        let charge = rayonCharge > 0 || rayonX != nil
        let visibles = (phase == .eveil || phase == .combat || phase == .perdu) && hb > 2 * rayonOeil
        for (s, (o, p)) in zip([-1.0, 1.0], zip(yeux, pupilles)) {
            let c = CGPoint(x: n.midX + CGFloat(s) * ecart, y: yOeil)
            o.path = CGPath(ellipseIn: CGRect(x: -rayonOeil, y: -rayonOeil, width: 2 * rayonOeil, height: 2 * rayonOeil), transform: nil)
            o.position = c
            o.fillColor = charge ? rouge : .white
            o.isHidden = !visibles
            let vers = CGPoint(x: hx - c.x, y: hy - c.y)
            let l = max(1, hypot(vers.x, vers.y))
            p.path = CGPath(ellipseIn: CGRect(x: -rayonOeil * 0.45, y: -rayonOeil * 0.45, width: rayonOeil * 0.9, height: rayonOeil * 0.9), transform: nil)
            p.position = CGPoint(x: c.x + vers.x / l * rayonOeil * 0.45, y: c.y + vers.y / l * rayonOeil * 0.45)
            p.isHidden = o.isHidden || phase == .gagne
        }
        // il rame : la roue multicolore tourne à côté de sa tête
        roueTete.isHidden = gele <= 0
        roueTete.position = CGPoint(x: n.midX + demi + 22 * ks, y: n.minY - hb * 0.45)
        roueTete.zRotation = CGFloat(-temps * 9)
        let o = max(ouverture, phase == .perdu ? 1 : 0)
        let lw = (14 + 26 * o) * ks, lh = (3 + 18 * o) * ks
        gueule.path = CGPath(ellipseIn: CGRect(x: g0.x - lw / 2, y: g0.y - lh / 2, width: lw, height: lh), transform: nil)
        gueule.isHidden = sortie < 0.4
        let w: CGFloat = 150 * ks
        let r = CGRect(x: n.midX - w / 2, y: bas - 22 * ks, width: w, height: 6 * ks)
        barreFond.path = CGPath(roundedRect: r, cornerWidth: 3 * ks, cornerHeight: 3 * ks, transform: nil)
        barrePV.path = CGPath(roundedRect: CGRect(x: r.minX, y: r.minY, width: w * CGFloat(max(0, pv) / SceneJeu.pvMax), height: r.height),
                              cornerWidth: 3 * ks, cornerHeight: 3 * ks, transform: nil)
        barreFond.isHidden = phase != .combat || sortie < 0.5
        barrePV.isHidden = barreFond.isHidden
    }

    // MARK: Les dessins des armes

    /// L'angle où pointe le curseur dessiné (vers le haut, un peu à gauche).
    private static let angleCurseur = atan2(CGFloat(11), CGFloat(-5))

    /// Le pointeur du Mac : noir, bordé de blanc.
    private static func curseur() -> SKTexture {
        let e: CGFloat = 8
        let w = 13 * e, h = 21 * e
        let ctx = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        // dessiné y vers le bas, la pointe en (1, 1)
        ctx.translateBy(x: 0, y: h)
        ctx.scaleBy(x: e, y: -e)
        let points: [CGPoint] = [CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 17), CGPoint(x: 4.6, y: 13.6), CGPoint(x: 7.2, y: 19.6),
                                 CGPoint(x: 9.6, y: 18.6), CGPoint(x: 7, y: 12.8), CGPoint(x: 12, y: 12.8)]
        ctx.addLines(between: points)
        ctx.closePath()
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
        ctx.setLineWidth(1.3)
        ctx.setLineJoin(.round)
        ctx.drawPath(using: .fillStroke)
        return SKTexture(cgImage: ctx.makeImage()!)
    }

    /// La roue multicolore (celle qui tourne quand le Mac rame).
    private static func roue() -> SKTexture {
        let d: CGFloat = 96
        let espace = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: Int(d), height: Int(d), bitsPerComponent: 8, bytesPerRow: 0,
                            space: espace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let c = CGPoint(x: d / 2, y: d / 2), r = d / 2 - 2
        let couleurs: [(CGFloat, CGFloat, CGFloat)] = [(0.2, 0.5, 1), (0.55, 0.3, 0.95), (0.95, 0.25, 0.55),
                                                      (1, 0.45, 0.15), (1, 0.82, 0.1), (0.3, 0.8, 0.3)]
        for (i, col) in couleurs.enumerated() {
            let a0 = CGFloat(i) / 6 * 2 * .pi + .pi / 2, a1 = CGFloat(i + 1) / 6 * 2 * .pi + .pi / 2
            ctx.move(to: c)
            ctx.addArc(center: c, radius: r, startAngle: a0, endAngle: a1, clockwise: false)
            ctx.closePath()
            ctx.setFillColor(CGColor(srgbRed: col.0, green: col.1, blue: col.2, alpha: 1))
            ctx.fillPath()
        }
        // le reflet
        let reflet = CGGradient(colorsSpace: espace, colors: [CGColor(gray: 1, alpha: 0.7), CGColor(gray: 1, alpha: 0)] as CFArray,
                                locations: [0, 1])!
        ctx.addEllipse(in: CGRect(x: 2, y: 2, width: d - 4, height: d - 4))
        ctx.clip()
        let o = CGPoint(x: d * 0.38, y: d * 0.66)
        ctx.drawRadialGradient(reflet, startCenter: o, startRadius: 0, endCenter: o, endRadius: d * 0.5, options: [])
        return SKTexture(cgImage: ctx.makeImage()!)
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
}

extension Notification.Name {
    static let recommencerGulp = Notification.Name("recommencerGulp")
}
