import AppKit
import SpriteKit

/// GULP · Bureau (23/10, brief d'Erwan : « un jeu simple et ludique qui utilise l'environnement macOS ; derrière
/// l'encoche, un monstre qui a fusionné avec elle ; son but : nous empêcher de le détruire, il se défend ; nous, le
/// détruire ; les flèches et espace ; le personnage se construit avec la tête de l'app Finder »).
///
/// Game design (choix de lead) :
/// - Par le bas : ton héros marche sur ton vrai Dock (← →), saute (↑), tire vers le haut (espace).
/// - Ton héros est fait de ton Mac : la tête Finder, le corps tiré de ton Dock (Heros.swift). Au lancement, les
///   icônes sortent du Dock et s'assemblent.
/// - Tes vies se voient sur lui : chaque coup lui fait perdre un membre ; sans membres, le coup suivant emporte la tête.
/// - Le monstre fait corps avec l'encoche (sa taille ne change jamais). Il se défend : il sort pour attaquer puis se
///   cache dans l'encoche (invulnérable : on voit ses yeux guetter) ; trop touché, il se cache plus tôt.
/// - Il te lance TES apps (les icônes de ton Dock) qui rebondissent ; une pluie d'icônes ; puis, furieux, le rayon de
///   ses yeux qui balaie le Dock (à sauter). Tes tirs font éclater ses projectiles.
/// - Trois colères (selon sa vie) ; un combat d'environ deux minutes.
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

    // MARK: Le héros
    private let heros: Heros
    private var hx: CGFloat = 0
    private var hy: CGFloat = 0
    private var hvx: CGFloat = 0
    private var hvy: CGFloat = 0
    private var auSol = true
    private var marche: CGFloat = 0
    private var intouchable: Double = 0
    private var rechargement: Double = 0
    private var tirs: [SKShapeNode] = []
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
    private var apparition: CGFloat
    private static let pvMax: Double = 260
    private var pv = SceneJeu.pvMax
    private var blesse: Double = 0
    private var coupsCetteSortie = 0
    private var avantAttaque: Double = 0.4
    private var ouverture: CGFloat = 0
    private var colere: Int { pv > SceneJeu.pvMax * 0.66 ? 1 : (pv > SceneJeu.pvMax * 0.33 ? 2 : 3) }
    private var colereAvant = 1
    /// Le rayon des yeux : sa charge (yeux rouges), puis le point d'impact qui balaie le Dock.
    private var rayonCharge: Double = 0
    private var rayonX: CGFloat?
    private var rayonSens: CGFloat = 1
    private let rayon = SKShapeNode()
    private var icones: [SKTexture] = []

    private final class Projectile {
        let noeud: SKSpriteNode
        var v: CGVector
        let rayon: CGFloat
        var rebonds = 0
        var t: Double = 0
        let spin: CGFloat
        init(_ n: SKSpriteNode, _ v: CGVector, _ r: CGFloat, _ s: CGFloat) { noeud = n; self.v = v; rayon = r; spin = s }
    }
    private var projectiles: [Projectile] = []
    private var eclats: [(SKShapeNode, Double)] = []
    private var differes: [(Double, () -> Void)] = []

    // MARK: Ce qu'on lit
    private let titre = SKLabelNode()
    private let sousTitre = SKLabelNode()
    private let aide = SKLabelNode()
    private let pauseLabel = SKLabelNode()

    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)
    private let cyan = NSColor(srgbRed: 0.35, green: 0.95, blue: 1, alpha: 1)

    init(bureau: Bureau, papier: ScenePapier) {
        self.bureau = bureau
        self.papier = papier
        apparition = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        ks = min(1.5, k)
        heros = Heros(echelle: ks * 1.3)
        super.init(size: bureau.taille)
        backgroundColor = .clear
        scaleMode = .resizeFill
        icones = Heros.iconesDuDock().map { SKTexture(cgImage: Heros.image($0.1, 96)) }
        construire()
        commencer()
    }

    required init?(coder: NSCoder) { fatalError() }

    private var sol: CGFloat { bureau.hautDock > 8 ? bureau.hautDock : 0 }
    private var g: CGFloat { 2600 * ks }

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
        aide.text = "← →  bouger     ↑  sauter     espace  tirer"
        aide.position = CGPoint(x: size.width / 2, y: sol + heros.hauteur + 60 * ks)
        etiquette(pauseLabel, 15, .semibold)
        pauseLabel.text = "Pause · reviens sur GULP pour reprendre"
        pauseLabel.position = CGPoint(x: size.width / 2, y: size.height * 0.45)
        pauseLabel.isHidden = true
        for l in [titre, sousTitre, aide, pauseLabel] { addChild(l) }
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

    /// Le héros sort du Dock en pièces : chaque icône part de sa place dans le Dock (à peu près) vers son corps.
    private func commencer() {
        hx = size.width / 2
        hy = sol
        heros.racine.position = CGPoint(x: hx, y: hy)
        let reglages = UserDefaults(suiteName: "com.apple.dock")
        let tuile = CGFloat(reglages?.double(forKey: "tilesize") ?? 0) > 0 ? CGFloat(reglages!.double(forKey: "tilesize")) : 56
        let n = CGFloat(Heros.iconesDuDock().count + 4)
        let pas = tuile * 1.12
        let gauche = size.width / 2 - (n - 1) / 2 * pas
        for p in Heros.Partie.allCases {
            let rang = p == .tete ? 0 : CGFloat(p.rawValue)
            departs[p] = CGPoint(x: gauche + rang * pas - hx, y: max(8, sol * 0.5) - hy)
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
            heros.poser(marche: 0, enLAir: false)
            // il ouvre les yeux dans l'encoche, puis il sort
            if phaseDepuis > 0.9 { sortie = min(1, sortie + CGFloat(dt / 0.6)) }
            if phaseDepuis > 1.7 { changer(.combat); etat = .dehors; etatDepuis = 0; dureeEtat = 2.6 }
        case .combat:
            piloter(dt)
            monstre(dt)
        case .gagne:
            sortie = max(0, sortie - CGFloat(dt / 1.4))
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
        aide.alpha = phase == .combat ? CGFloat(max(0, min(1, (7 - phaseDepuis) / 1.5))) : 0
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

    // MARK: Le héros : bouger, sauter, tirer

    private func piloter(_ dt: Double) {
        var voulu: CGFloat = 0
        var saute = touches.contains(126)
        var tire = touches.contains(49)
        if robot { (voulu, saute, tire) = pilote() }
        else {
            if touches.contains(123) { voulu -= 1 }
            if touches.contains(124) { voulu += 1 }
        }
        hvx += (voulu * 560 * ks - hvx) * CGFloat(min(1, dt * 12))
        hx = max(30 * ks, min(size.width - 30 * ks, hx + hvx * CGFloat(dt)))
        if auSol, saute, phase == .combat { hvy = 1000 * ks; auSol = false }
        if !auSol {
            hvy -= g * CGFloat(dt)
            hy += hvy * CGFloat(dt)
            if hy <= sol { hy = sol; hvy = 0; auSol = true }
        }
        if auSol, abs(hvx) > 40 { marche += CGFloat(dt) * 14 * (hvx > 0 ? 1 : -1) }
        heros.racine.position = CGPoint(x: hx, y: hy)
        heros.racine.xScale = hvx < -30 ? -1 : (hvx > 30 ? 1 : heros.racine.xScale)
        heros.poser(marche: marche, enLAir: !auSol)
        heros.racine.alpha = intouchable > 0 ? (Int(temps * 16) % 2 == 0 ? 0.3 : 1) : 1
        rechargement -= dt
        if tire, rechargement <= 0, tirs.count < 4, phase == .combat {
            rechargement = 0.15
            let l = SKShapeNode(rect: CGRect(x: -2, y: 0, width: 4, height: 26 * ks), cornerRadius: 2)
            l.fillColor = cyan
            l.strokeColor = cyan.withAlphaComponent(0.4)
            l.glowWidth = 3
            l.position = CGPoint(x: hx, y: hy + heros.sommet)
            l.zPosition = 28
            addChild(l)
            tirs.append(l)
        }
    }

    /// La démo et la capture : il se place sous le monstre quand il est dehors, fuit ce qui tombe sur lui, saute le rayon.
    private func pilote() -> (CGFloat, Bool, Bool) {
        var cible = bureau.encoche.midX + CGFloat(sin(temps * 0.7)) * 120
        var fuite: CGFloat = 0
        for p in projectiles where p.v.dy < 0 || p.noeud.position.y < sol + 200 {
            let t = max(0.05, (p.noeud.position.y - sol) / max(60, -p.v.dy))
            let ou = p.noeud.position.x + p.v.dx * t
            let dx = hx - ou
            if t < 1.0, abs(dx) < 110 * ks { fuite += (dx >= 0 ? 1 : -1) }
        }
        if fuite != 0 { cible = hx + fuite * 300 }
        var saute = false
        if let rx = rayonX, abs(rx - hx) < 220 * ks, (rx - hx) * rayonSens < 0 { saute = true }
        return (max(-1, min(1, (cible - hx) / 60)), saute, true)
    }

    private func tirer(_ dt: Double) {
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        tirs.removeAll { l in
            l.position.y += CGFloat(dt) * 1900
            let pointe = CGPoint(x: l.position.x, y: l.position.y + 26 * ks)
            // une icône lancée : elle éclate
            if let p = projectiles.first(where: { hypot($0.noeud.position.x - pointe.x, $0.noeud.position.y - pointe.y) < $0.rayon + 6 }) {
                eclat(p.noeud.position, .white)
                p.t = 99
                l.removeFromParent(); return true
            }
            // le monstre dehors : touché ; caché, le tir s'écrase sur l'encoche
            if phase == .combat, pointe.y >= bas + 4, abs(pointe.x - cx) < demi * 0.95 {
                if sortie > 0.6 {
                    pv -= 1
                    blesse = 0.1
                    coupsCetteSortie += 1
                    eclat(pointe, rouge)
                    if pv <= 0 { gagner() }
                } else {
                    eclat(CGPoint(x: pointe.x, y: bureau.encoche.minY), .white)
                }
                l.removeFromParent(); return true
            }
            if pointe.y > bureau.encoche.minY { l.removeFromParent(); return true }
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
        }
        switch etat {
        case .cache:
            sortie = max(0, sortie - CGFloat(dt / 0.3))
            if etatDepuis > dureeEtat { etat = .sort; etatDepuis = 0 }
        case .sort:
            sortie = min(1, sortie + CGFloat(dt / 0.4))
            if sortie >= 1 {
                etat = .dehors; etatDepuis = 0
                dureeEtat = [2.6, 3.0, 3.4][colere - 1]
                coupsCetteSortie = 0
                avantAttaque = 0.3
            }
        case .dehors:
            attaquer(dt)
            // trop touché, il se protège : il rentre plus tôt
            if etatDepuis > dureeEtat || coupsCetteSortie >= 9 + 3 * colere, rayonX == nil, rayonCharge <= 0 {
                etat = .rentre; etatDepuis = 0
            }
        case .rentre:
            sortie = max(0, sortie - CGFloat(dt / 0.35))
            ouverture += (0 - ouverture) * CGFloat(min(1, dt * 8))
            if sortie <= 0 {
                etat = .cache; etatDepuis = 0
                dureeEtat = [1.6, 1.2, 0.9][colere - 1] * Double.random(in: 0.8...1.25)
            }
        }
        rayonAvance(dt)
    }

    private func attaquer(_ dt: Double) {
        avantAttaque -= dt
        ouverture += ((avantAttaque < 0.3 ? 1 : 0.15) - ouverture) * CGFloat(min(1, dt * 10))
        guard avantAttaque <= 0, rayonX == nil, rayonCharge <= 0 else { return }
        avantAttaque = [1.15, 0.9, 0.75][colere - 1]
        let choix: Int
        switch colere {
        case 1: choix = 0
        case 2: choix = Bool.random() ? 0 : 1
        default: choix = [0, 1, 2, 2].randomElement()!
        }
        switch choix {
        case 0:
            // il te crache tes apps, en cloche, droit sur toi : elles rebondissent sur le Dock
            for n in 0..<colere {
                differer(Double(n) * 0.18) { [weak self] in self?.cracherIcone(vers: (self?.hx ?? 0) + CGFloat.random(in: -140...140) * CGFloat(n)) }
            }
        case 1:
            // une pluie d'icônes, sur une large bande autour de toi
            for n in 0..<(6 + 3 * colere) {
                differer(Double(n) * 0.07) { [weak self] in
                    guard let self, self.phase == .combat else { return }
                    let x = self.hx + CGFloat.random(in: -520...520) * self.ks
                    self.lancerIcone(depuis: CGPoint(x: max(20, min(self.size.width - 20, x)), y: self.size.height - self.bureau.barreMenus - 10),
                                     v: CGVector(dx: CGFloat.random(in: -40...40), dy: -CGFloat.random(in: 120...260) * self.ks),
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

    private func cracherIcone(vers cible: CGFloat) {
        guard phase == .combat else { return }
        let (_, _, g0, _) = geometrie()
        let t: CGFloat = 1.15
        let gp = 1300 * ks
        let vx = (max(40, min(size.width - 40, cible)) - g0.x) / t
        let vy = (sol + 20 * ks - g0.y + 0.5 * gp * t * t) / t
        lancerIcone(depuis: g0, v: CGVector(dx: vx, dy: vy), taille: 44 * ks)
    }

    private func lancerIcone(depuis p: CGPoint, v: CGVector, taille: CGFloat) {
        guard let tex = icones.randomElement() else { return }
        let n = SKSpriteNode(texture: tex, size: CGSize(width: taille, height: taille))
        n.position = p
        n.zPosition = 26
        addChild(n)
        projectiles.append(Projectile(n, v, taille * 0.42, CGFloat.random(in: -5...5)))
    }

    private func projectilesVolent(_ dt: Double) {
        let gp = 1300 * ks
        let corpsHeros = CGRect(x: hx - 22 * ks, y: hy, width: 44 * ks, height: heros.hauteur * 0.92)
        projectiles.removeAll { p in
            p.t += dt
            if p.t > 6 { p.noeud.removeFromParent(); return true }
            p.v.dy -= gp * CGFloat(dt)
            p.noeud.position.x += p.v.dx * CGFloat(dt)
            p.noeud.position.y += p.v.dy * CGFloat(dt)
            p.noeud.zRotation += p.spin * CGFloat(dt)
            // il rebondit sur le Dock, deux fois, puis s'efface
            if p.noeud.position.y - p.rayon < sol, p.v.dy < 0 {
                p.noeud.position.y = sol + p.rayon
                p.rebonds += 1
                p.v.dy = -p.v.dy * 0.55
                p.v.dx *= 0.8
                if p.rebonds > 2 { p.t = 5.6 }
            }
            if p.t > 5.6 { p.noeud.alpha = max(0, p.noeud.alpha - CGFloat(dt) * 4) }
            if p.noeud.position.x < -60 || p.noeud.position.x > size.width + 60 { p.noeud.removeFromParent(); return true }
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
            if rayonCharge <= 0 { rayonX = rayonSens > 0 ? 0 : size.width }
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
        // il te touche si tu es au sol (ou trop bas) là où il passe
        if phase == .combat, abs(x - hx) < 26 * ks, hy < sol + 46 * ks { touche(depuis: impact) }
        if x < -20 || x > size.width + 20 { rayonX = nil; rayon.path = nil }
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
        n.setScale(heros.racine.xScale < 0 ? -1 : 1)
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
        for p in projectiles { p.t = 5.6 }
        ecrire(titre, "Encoche libérée")
        ecrire(sousTitre, "En \(Int(temps / 60)) min \(String(format: "%02d", Int(temps) % 60)) · espace pour rejouer · échap pour quitter")
        titre.isHidden = false
        sousTitre.isHidden = false
        // il recrache tes apps en feu d'artifice
        for n in 0..<10 {
            differer(Double(n) * 0.08) { [weak self] in
                guard let self else { return }
                let (_, _, g0, _) = self.geometrie()
                self.lancerIcone(depuis: g0, v: CGVector(dx: CGFloat.random(in: -500...500) * self.ks, dy: CGFloat.random(in: 200...700) * self.ks),
                                 taille: 40 * self.ks)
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
        // la tête Finder s'envole dans l'encoche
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

    /// Sa forme : l'encoche, et sous elle sa tête noire qui pend (toujours la même taille) ; le bas, la gueule, la
    /// demi-largeur.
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
        let hb = max(0, 64 * k * sortie + respire)
        let demi = max(n.width * 0.34, 34) * k * min(1, sortie * 1.4)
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
        // ses yeux : dehors, dans sa tête ; caché, ils guettent dans l'encoche (plus petits)
        let guette = phase == .eveil || phase == .combat || phase == .perdu
        let rayonOeil = (sortie > 0.3 ? 7.5 : 4.5) * ks
        let yOeil = sortie > 0.3 ? n.minY - hb * 0.4 : n.midY - 2
        let ecart = sortie > 0.3 ? demi * 0.4 : n.width * 0.18
        let charge = rayonCharge > 0 || rayonX != nil
        for (s, (o, p)) in zip([-1.0, 1.0], zip(yeux, pupilles)) {
            let c = CGPoint(x: n.midX + CGFloat(s) * ecart, y: yOeil)
            o.path = CGPath(ellipseIn: CGRect(x: -rayonOeil, y: -rayonOeil, width: 2 * rayonOeil, height: 2 * rayonOeil), transform: nil)
            o.position = c
            o.fillColor = charge ? rouge : .white
            o.isHidden = !guette || (phase == .eveil && phaseDepuis < 0.3)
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
