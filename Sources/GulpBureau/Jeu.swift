import AppKit
import SpriteKit

/// GULP · Bureau : un combat contre le monstre de l'encoche, sur ton vrai bureau.
///
/// Brief d'Erwan (23/10) : un jeu simple et ludique dans l'environnement macOS ; derrière l'encoche, un monstre qui a
/// fusionné avec elle et se défend ; nous, le détruire ; flèches et espace ; le héros se construit avec la tête Finder.
/// Ses retours après la première partie : rester dessous et tirer sans arrêt faussait tout (il ne pouvait plus rien
/// lancer) ; le Dock, c'est ma base ; qu'il lance les apps en courbe, pour que ↑ (sauter) et ↓ (se baisser) servent ;
/// ramasser des choses pour améliorer ses tirs. Et l'encoche d'un MacBook n'a pas de pixels : rien ne s'y dessine.
///
/// Game design :
/// - Le Dock est ta base : tu ne te déplaces que dessus (← →), tu sautes (↑), tu te baisses (↓), tu tires (espace).
/// - Ton canon chauffe (la tête Finder rougit) : surchauffe, plus de tir un instant. Tirer sans arrêt ne marche plus,
///   et tes tirs n'arrêtent pas ce qu'il lance : il faut esquiver.
/// - Il lance tes apps en courbe : sur le côté, elles reviennent en rasant le Dock (saute) ou à hauteur de tête
///   (baisse-toi) ; en cloche, elles retombent où tu es (décale-toi) ; puis une pluie ; furieux, le rayon de ses yeux.
/// - Il se défend : il sort pour attaquer, puis se cache (ses yeux guettent juste sous l'encoche) ; trop touché, il
///   rentre plus tôt. Trois colères.
/// - Une app de ton Dock rebondit parfois (comme quand elle réclame ton attention) : passe dessus. Tir triple, tir
///   rapide, méga-tir, ou, s'il te manque un membre, elle le remplace.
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
    private var tripleJusqua: Double = 0
    private var rapideJusqua: Double = 0
    private var megaTirs = 0
    private final class Tir {
        let noeud: SKShapeNode
        let v: CGVector
        let degats: Double
        init(_ n: SKShapeNode, _ v: CGVector, _ d: Double) { noeud = n; self.v = v; degats = d }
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
    private static let pvMax: Double = 260
    private var pv = SceneJeu.pvMax
    private var blesse: Double = 0
    private var coupsCetteSortie = 0
    private var avantAttaque: Double = 0.4
    private var ouverture: CGFloat = 0
    private var colere: Int { pv > SceneJeu.pvMax * 0.66 ? 1 : (pv > SceneJeu.pvMax * 0.33 ? 2 : 3) }
    private var colereAvant = 1
    private var rayonCharge: Double = 0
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
        // en courbe : de la gueule vers un côté (`cote`), puis à l'horizontale, vers l'autre côté
        var depart = CGPoint.zero
        var cote = CGPoint.zero
        var sens: CGFloat = 1
        var retour = false
        init(_ n: SKSpriteNode, _ g: Genre, _ v: CGVector, _ r: CGFloat, _ s: CGFloat) {
            noeud = n; genre = g; self.v = v; rayon = r; spin = s
        }
    }
    private var projectiles: [Projectile] = []

    private final class Bonus {
        let noeud: SKSpriteNode
        let x: CGFloat
        var t: Double = 0
        init(_ n: SKSpriteNode, _ x: CGFloat) { noeud = n; self.x = x }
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
        // le canon chauffe ; surchauffé, il se tait un instant
        let rapide = temps < rapideJusqua
        surchauffe = max(0, surchauffe - dt)
        chaleur = max(0, chaleur - CGFloat(dt) * 0.42)
        heros.chauffer(surchauffe > 0 ? 1 : chaleur)
        rechargement -= dt
        guard tire, rechargement <= 0, surchauffe <= 0, tirs.count < 9 else { return }
        rechargement = rapide ? 0.08 : 0.14
        let mega = megaTirs > 0
        if mega { megaTirs -= 1 }
        let angles: [CGFloat] = temps < tripleJusqua ? [-0.2, 0, 0.2] : [0]
        for a in angles {
            let l = SKShapeNode(rect: CGRect(x: mega ? -6 : -2, y: 0, width: mega ? 12 : 4, height: (mega ? 40 : 26) * ks),
                                cornerRadius: mega ? 6 : 2)
            l.fillColor = mega ? or : cyan
            l.strokeColor = (mega ? or : cyan).withAlphaComponent(0.4)
            l.glowWidth = mega ? 6 : 3
            l.position = CGPoint(x: hx, y: hy + heros.sommet(accroupi: accroupi))
            l.zRotation = -a
            l.zPosition = 28
            addChild(l)
            tirs.append(Tir(l, CGVector(dx: sin(a) * 1900, dy: cos(a) * 1900), mega ? 6 : 1))
        }
        if !rapide {
            chaleur += 0.12
            if chaleur >= 1 {
                chaleur = 1
                surchauffe = 1.3
                dire("Surchauffe !", rouge)
            }
        }
    }

    /// La démo et la capture : il esquive (saute ce qui rase, se baisse sous ce qui vole haut, se décale), ramasse les
    /// bonus, se place sous le monstre quand il sort, et tire sans surchauffer.
    private func pilote() -> (CGFloat, Bool, Bool, Bool) {
        var cible = bureau.encoche.midX + CGFloat(sin(temps * 0.7)) * 120
        if let b = bonus { cible = b.x }
        var saute = false, baisse = false, fuite: CGFloat = 0
        for p in projectiles {
            let dx = p.noeud.position.x - hx
            switch p.genre {
            case .rasant where p.retour && dx * p.sens < 0 && abs(dx) < 190 * ks: saute = true
            case .haut where p.retour && dx * p.sens < 0 && abs(dx) < 260 * ks: baisse = true
            case .cloche, .pluie:
                let t = max(0.05, (p.noeud.position.y - sol) / max(60, -p.v.dy))
                let ou = p.noeud.position.x + p.v.dx * t
                if t < 1.0, abs(hx - ou) < 110 * ks { fuite += (hx >= ou ? 1 : -1) }
            default: break
            }
        }
        if fuite != 0 { cible = hx + fuite * 300 }
        if let rx = rayonX, abs(rx - hx) < 220 * ks, (rx - hx) * rayonSens < 0 { saute = true }
        let tire = sortie > 0.6 && chaleur < 0.8
        return (max(-1, min(1, (cible - hx) / 60)), saute, baisse && !saute, tire)
    }

    private func tirer(_ dt: Double) {
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        tirs.removeAll { t in
            t.noeud.position.x += t.v.dx * CGFloat(dt)
            t.noeud.position.y += t.v.dy * CGFloat(dt)
            let pointe = t.noeud.position
            // le monstre dehors : touché ; caché, le tir s'écrase sous l'encoche
            if phase == .combat, pointe.y >= bas + 4, abs(pointe.x - cx) < demi * 0.95 {
                if sortie > 0.6 {
                    pv -= t.degats
                    blesse = 0.1
                    coupsCetteSortie += 1
                    eclat(pointe, t.degats > 1 ? or : rouge)
                    if pv <= 0 { gagner() }
                } else {
                    eclat(CGPoint(x: pointe.x, y: bas), .white)
                }
                t.noeud.removeFromParent(); return true
            }
            if pointe.y > bureau.encoche.minY || pointe.x < 0 || pointe.x > size.width {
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
        guard avantAttaque <= 0, rayonX == nil, rayonCharge <= 0 else { return }
        avantAttaque = [1.35, 1.1, 0.9][colere - 1]
        var tirages: [(Int, Double)] = [(0, 3), (1, 2)]
        if colere >= 2 { tirages += [(2, 1.4), (3, 1.2)] }
        if colere >= 3 { tirages += [(4, 1.1)] }
        var r = Double.random(in: 0..<tirages.reduce(0) { $0 + $1.1 })
        var choix = 0
        for (c, w) in tirages { r -= w; if r < 0 { choix = c; break } }
        switch choix {
        case 0:
            // en courbe par le côté : il revient en rasant le Dock (saute) ou à hauteur de tête (baisse-toi)
            courbe(Bool.random() ? .rasant : .haut)
        case 1:
            // en cloche, droit sur toi : décale-toi
            for n in 0..<colere {
                differer(Double(n) * 0.2) { [weak self] in
                    guard let self else { return }
                    self.cloche(vers: self.hx + CGFloat.random(in: -120...120) * CGFloat(n))
                }
            }
        case 2:
            // deux courbes de suite, une basse puis une haute (ou l'inverse)
            let premiere: Genre = Bool.random() ? .rasant : .haut
            courbe(premiere)
            differer(0.75) { [weak self] in self?.courbe(premiere == .rasant ? .haut : .rasant) }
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

    /// Une app lancée par le côté : elle part de la gueule, file au-delà d'un bord du Dock, puis revient à l'horizontale
    /// à la hauteur choisie (au ras du Dock, ou à hauteur de tête), tout le long du Dock.
    private func courbe(_ genre: Genre) {
        guard phase == .combat else { return }
        let (_, _, g0, _) = geometrie()
        let depuisGauche = Bool.random()
        let h = genre == .rasant ? sol + 26 * ks : sol + heros.hauteur * 0.8
        let p = lancer(genre, depuis: g0, v: .zero, taille: 46 * ks)
        p.depart = g0
        p.cote = CGPoint(x: depuisGauche ? dockMin - 120 * ks : dockMax + 120 * ks, y: h)
        p.sens = depuisGauche ? 1 : -1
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
        addChild(n)
        let proj = Projectile(n, genre, v, taille * 0.42, CGFloat.random(in: -6...6))
        projectiles.append(proj)
        return proj
    }

    private func projectilesVolent(_ dt: Double) {
        let gp = 1300 * ks
        let corpsHeros = CGRect(x: hx - 22 * ks, y: hy, width: 44 * ks, height: hauteurHeros * 0.95)
        projectiles.removeAll { p in
            p.t += dt
            switch p.genre {
            case .rasant, .haut:
                if !p.retour {
                    // l'aller : une courbe de la gueule vers le côté
                    let u = CGFloat(min(1, p.t / 0.95))
                    let c = CGPoint(x: p.cote.x, y: p.depart.y)
                    let a = 1 - u
                    p.noeud.position = CGPoint(x: a * a * p.depart.x + 2 * a * u * c.x + u * u * p.cote.x,
                                               y: a * a * p.depart.y + 2 * a * u * c.y + u * u * p.cote.y)
                    if u >= 1 { p.retour = true }
                } else {
                    // le retour, à l'horizontale, tout le long du Dock
                    p.noeud.position.x += p.sens * (760 + 90 * CGFloat(colere)) * ks * CGFloat(dt)
                    if (p.sens > 0 && p.noeud.position.x > dockMax + 160 * ks) || (p.sens < 0 && p.noeud.position.x < dockMin - 160 * ks) {
                        p.noeud.removeFromParent(); return true
                    }
                }
                p.noeud.zRotation += 14 * CGFloat(dt) * -p.sens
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
            if phase == .combat, p.t < 5.6, corpsHeros.insetBy(dx: -p.rayon * 0.6, dy: -p.rayon * 0.6).contains(p.noeud.position) {
                touche(depuis: p.noeud.position)
                eclat(p.noeud.position, rouge)
                p.noeud.removeFromParent()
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

    /// De temps en temps, une app de ton Dock rebondit (comme quand elle réclame ton attention) : passe dessus.
    private func bonusDuDock(_ dt: Double) {
        if let b = bonus {
            b.t += dt
            // les rebonds du Dock : de plus en plus bas
            let saut = abs(sin(CGFloat(b.t) * 5.5)) * 46 * ks * CGFloat(max(0.35, 1 - b.t / 9))
            b.noeud.position = CGPoint(x: b.x, y: sol + b.noeud.size.height * 0.5 + saut)
            if abs(hx - b.x) < 44 * ks, hy < sol + 120 * ks {
                ramasser()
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
        let n = SKSpriteNode(texture: icones[(rang - 1) % max(1, icones.count)], size: CGSize(width: 46 * ks, height: 46 * ks))
        n.zPosition = 29
        let halo = SKShapeNode(circleOfRadius: 30 * ks)
        halo.strokeColor = or
        halo.lineWidth = 2.5
        halo.glowWidth = 4
        halo.zPosition = -1
        n.addChild(halo)
        addChild(n)
        bonus = Bonus(n, x)
    }

    private func ramasser() {
        if heros.manque, Double.random(in: 0...1) < 0.6, heros.reparer() != nil {
            dire("Un membre de rechange !", or)
            return
        }
        switch Int.random(in: 0..<3) {
        case 0: tripleJusqua = temps + 10; dire("Tir triple !", or)
        case 1: rapideJusqua = temps + 10; chaleur = 0; surchauffe = 0; dire("Tir rapide, sans surchauffe !", or)
        default: megaTirs = 6; dire("Méga-tirs !", or)
        }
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
        for p in projectiles { p.noeud.removeFromParent() }
        projectiles = []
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
        "phase \(phase) · \(Int(temps)) s · colère \(colere) · monstre \(Int(max(0, pv))) PV (\(etat)) · héros \(heros.restants.count) membres"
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
