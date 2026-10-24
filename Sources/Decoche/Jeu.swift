import AppKit
import SpriteKit

/// Décoche (ex-GULP · Bureau) : un combat contre le monstre de l'encoche, sur ton vrai bureau ; tu lui décoches tes
/// curseurs, les flèches du Mac (le nom : décocher une flèche, et l'encoche où il vit).
///
/// Brief d'Erwan (23/10) : un jeu simple et ludique dans l'environnement macOS ; derrière l'encoche, un monstre qui a
/// fusionné avec elle et se défend ; nous, le détruire ; flèches et espace ; le héros se construit avec la tête Finder.
/// Ses retours, partie après partie : le Dock, c'est ma base ; l'encoche d'un MacBook n'a pas de pixels (rien ne s'y
/// dessine) ; rester au milieu et tirer en continu fausse le jeu (redit deux fois) ; les tirs doivent casser les apps
/// lancées ; pas sûr des apps qui arrivent du Dock ; sans jambes, coller au Dock ; pouvoir récupérer ses membres ;
/// remplacer les lasers par des souris (le curseur de la souris) ; la fin n'est pas « avalé ».
///
/// Game design :
/// - Le Dock est ta base : tu ne te déplaces que dessus (← → ou Q D), tu sautes (↑ ou Z), tu lances un curseur (espace) ;
///   un mini menu au lancement (Jouer), à la fin (Rejouer), et sur échap (Reprendre).
/// - Les bonus ont leur halo bleu système (doré jusqu’au 24/10, flou) ; les halos rouge (ses apps) et vert (tes membres) ont été essayés puis retirés
///   (Erwan : « j'aime pas du tout, c'était mieux avant »).
/// - Tes curseurs (Erwan : « remplacer les lasers par des souris » ; la souris, c'est son curseur, la flèche) : 3 au
///   départ ; lancé, un curseur file pointe devant ; s'il le touche, il te le renvoie loin de toi : il se plante dans le
///   Dock, par la pointe ; rattrape-le au vol ou va le reprendre. Les mains vides, tu ne lances plus rien : impossible de
///   rester dessous à tirer sans arrêt, il faut courir. Ils cassent aussi ses apps (les grosses en deux coups).
/// - Il se défend : il sort pour attaquer, puis se cache (ses yeux guettent juste sous l'encoche) ; trop touché, il
///   rentre plus tôt. Trois colères. Il te balance tes apps, en cloche, sur toi ou sur tes curseurs plantés (les reprendre
///   est un risque) ; puis une pluie d'icônes ; furieux, le rayon de ses yeux balaie le Dock (saute).
/// - Tes vies se voient sur ton héros : un coup, un membre perdu, projeté loin sur le Dock, qui t'attend un court instant (passe
///   dessus pour le remettre ; il vise aussi ce que tu as laissé). Sans jambes, il se tasse sur le Dock, plus lent, il
///   saute moins haut.
/// - Une app de ton Dock rebondit parfois, avec une pastille rouge (comme quand elle réclame ton attention) : passe
///   dessus. La pastille dit ce qu'elle donne : un boost de tes curseurs (Erwan : « des boosts de notre arme ») ;
///   curseur géant (comme quand on secoue la souris : deux fois plus fort, casse tout d'un coup), viseur (ils vont le
///   chercher et te reviennent seuls ; Erwan le préfère, il a remplacé le copier-coller le 24/10), roue
///   multicolore (3 lancers, comme un frisbee : d'où que tu la lances, elle va le chercher ; s'il la prend, il rame),
///   et le bonus ++, plus rare : le curseur bazooka (2 roquettes,
///   5 coups chacune, casse tout autour) ; ou un curseur de plus (jusqu'à 5), ou un membre de rechange.
/// - Perdu : il te met à la corbeille (la Corbeille du Dock se soulève, la tête Finder plonge dedans, elle tremble et
///   se remplit, avec le son du Mac). Gagné : il tombe de l'encoche, s'écrase sur le Dock, recrache tes apps et y reste,
///   KO (Erwan : « il devrait rester dead sur le Dock »).
final class SceneJeu: SKScene {
    enum Phase { case accueil, montage, eveil, combat, gagne, perdu }
    private enum Etat { case cache, sort, dehors, rentre }

    let bureau: Bureau
    var touches: Set<UInt16> = []
    var robot = false
    var enPause = false
    private(set) var phase: Phase
    /// Appelé une fois, un instant après la fin (le temps de voir la tête filer à la corbeille, ou le feu d'artifice).
    var finie: (() -> Void)?
    private var finSignalee = false
    private var debut: Double = 0
    private var fin: Double?
    private var temps: Double = 0
    private var phaseDepuis: Double = 0
    private var dernier: TimeInterval = 0
    private let k: CGFloat
    private let ks: CGFloat

    // MARK: Le Dock, ta base
    /// Le Dock (lu par la vitrine, qui le dessine dessous).
    private(set) var dockMin: CGFloat
    private(set) var dockMax: CGFloat
    private(set) var pasDock: CGFloat
    private let nombreDock: Int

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
    private var departs: [Heros.Partie: CGPoint] = [:]
    private final class Tombe {
        let noeud: SKSpriteNode
        let partie: Heros.Partie
        var v: CGVector
        var spin: CGFloat
        var t: Double = 0
        var pose = false
        /// Posé : le halo bleu des bonus (à reprendre), l'anneau qui se vide (le temps qu'il reste), le fil en pointillés
        /// jusqu'à sa place vide sur le héros (Erwan : « on distingue mal que l'on peut récupérer un membre »).
        let halo = SKShapeNode(), anneau = SKShapeNode(), fil = SKShapeNode()
        init(_ n: SKSpriteNode, _ p: Heros.Partie, _ v: CGVector, _ s: CGFloat) { noeud = n; partie = p; self.v = v; spin = s }
        func retirer() { noeud.removeFromParent(); halo.removeFromParent(); anneau.removeFromParent(); fil.removeFromParent() }
    }
    private var tombes: [Tombe] = []
    /// Le temps pour reprendre un membre tombé (2,6 s avant le 24/10).
    private let fenetreMembre = 3.2
    /// Les deux premières fois, une bulle le dit en toutes lettres.
    private var bullesMembre = 0
    private var coupsRecus = 0
    private var rouesLancees = 0
    private var rouesQuiTouchent = 0
    private var rattrapes = 0

    // MARK: Tes curseurs (Erwan : « remplacer les lasers par des souris » ; la souris, c'est son curseur)
    private enum EtatCurseur { case monte, retombe, plante, revient }
    /// Un curseur normal, ou boosté (Erwan : les bonus, c'est des boosts de notre arme, les curseurs).
    private enum Sorte { case normal, geant, viseur, roue, bazooka }
    private final class Curseur {
        let noeud: SKSpriteNode
        var v: CGVector
        var etat = EtatCurseur.monte
        var t: Double = 0
        var sorte: Sorte
        var taille: CGSize
        init(_ n: SKSpriteNode, _ v: CGVector, _ s: Sorte, _ taille: CGSize) { noeud = n; self.v = v; sorte = s; self.taille = taille }
    }
    private var lances: [Curseur] = []
    private var possedes = 3
    private var enMain = 3
    /// Les curseurs en plus (le bonus « +1 ») sont temporaires (Erwan : « le 4e curseur devrait être temporaire ») :
    /// leur fin, et ceux à faire disparaître quand ils reviendront (partis quand leur temps est fini).
    private var extras: [Double] = []
    private var aRendre = 0
    private let dureeExtra = 15.0
    private var icCurseurs: [SKSpriteNode] = []
    /// Réduit d'un quart (Erwan, 24/10 : « diminuer un peu la taille des curseurs ») ; la touche ne bouge presque pas :
    /// elle se juge à la pointe, avec une portée fixe.
    private var tailleCurseur: CGSize { CGSize(width: 16 * ks, height: 26 * ks) }

    // MARK: Les boosts de tes curseurs, ramassés sur le Dock
    private enum Boost { case aucun, geant, viseur, roue, bazooka }
    private var boost = Boost.aucun
    private var boostJusqua: Double = 0
    private var boostDuree: Double = 1
    private var charges = 0
    private var chargesMax = 1
    private let jauge = SKShapeNode()
    private let texCurseur = SceneJeu.curseur()
    private let texRoue = SceneJeu.roue()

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
    /// Sa vie, en coups de curseur.
    /// La difficulté de cette partie (choisie dans le menu, Difficulte.swift) et ce qu'elle donne au monstre.
    private let niveau = Difficulte.actuelle
    private var pvMax: Double { niveau.vie }
    private lazy var pv = pvMax
    private var blesse: Double = 0
    private var coupsCetteSortie = 0
    private var avantAttaque: Double = 0.4
    private var ouverture: CGFloat = 0
    private var colere: Int { pv > pvMax * 0.66 ? 1 : (pv > pvMax * 0.33 ? 2 : 3) }
    private var colereAvant = 1
    // Sa chair (Erwan : « plus organique dans ses gestes, son comportement et sa mort ») : des ressorts qui suivent la
    // logique du jeu avec élan et retard. Le jeu (quand il est touchable, le rythme des attaques) n'en dépend pas.
    /// Sa sortie telle qu'on la voit : il dépasse un peu, se rattrape ; il se laisse aspirer en rentrant.
    private var vue: CGFloat = 0, vueV: CGFloat = 0
    /// Le bas de sa tête se penche vers toi, avec retard.
    private var penche: CGFloat = 0, pencheV: CGFloat = 0
    /// Touché : il se recroqueville, puis revient en ondulant.
    private var choc: CGFloat = 0, chocV: CGFloat = 0
    /// Il se ramasse avant de cracher (négatif), puis se jette en avant (positif).
    private var elan: CGFloat = 0, elanV: CGFloat = 0
    /// Touché : il pâlit un instant (au lieu de clignoter).
    private var flash: CGFloat = 0
    private var dernierBlesse: Double = 0
    /// Ses paupières : un clignement toutes les 2 à 5 s, parfois deux d'affilée.
    private var clin: CGFloat = 0, clinDepuis: Double = 9, prochainClin: Double = 2.5
    /// Son regard, qui suit avec retard ; caché, il jette des coups d'œil ailleurs.
    private var regard = CGVector(dx: 0, dy: -1), visee = CGVector(dx: 0, dy: -1), prochainCoupDOeil: Double = 0
    /// Vaincu : les secondes d'agonie avant qu'il se détache (convulsions, puis il s'étire comme une goutte).
    private var agonie: Double = 0
    /// Son corps tombé : les vitesses de ses déformations (de la gélatine), et ses derniers soubresauts.
    private var mouX: CGFloat = 0, mouY: CGFloat = 0, soubresauts = 0
    /// Son corps sur le Dock (Erwan, 24/10 : « ça devrait être davantage gélatineux, là on dirait une brique ») : plus un
    /// corps rigide aplati et penché, une flaque de gélatine posée à plat qui garde son volume : écrasée au choc, elle
    /// remonte, ondule, se tasse d'un côté et s'étale en fondant.
    private struct Flaque {
        /// Sa demi-largeur, et sa vitesse ; sa hauteur s'en déduit (l'aire est gardée).
        var l: CGFloat, lV: CGFloat
        /// Où est son sommet, de -1 (à gauche) à 1 (à droite).
        var sommet: CGFloat, sommetV: CGFloat = 0
        /// Une onde qui court sur son dos.
        var ride: CGFloat = 0, rideV: CGFloat
        let aire: CGFloat, l0: CGFloat, cote: CGFloat
    }
    private var flaque: Flaque?
    private var rayonCharge: Double = 0
    private var gele: Double = 0
    private let roueTete = SKSpriteNode()
    private var rayonX: CGFloat?
    private var rayonSens: CGFloat = 1
    private let rayon = SKShapeNode()
    /// Pendant qu'il charge : une ligne pointillée sur le Dock, la flèche du côté d'où le rayon partira.
    private let annonce = SKShapeNode()
    private var icones: [SKTexture] = []
    private var versCorbeille: (SKSpriteNode, CGPoint)?
    // la fin perdue : la Corbeille du Dock, ses textures vide et pleine, les boules de papier
    private let corbeille = SKSpriteNode()
    private let texCorbeille = SKTexture(cgImage: Heros.image(Heros.corbeille(pleine: false), 256))
    private let texCorbeillePleine = SKTexture(cgImage: Heros.image(Heros.corbeille(pleine: true), 256))
    private var papiers: [(SKShapeNode, CGVector, Double)] = []
    // la fin gagnée : son corps qui tombe de l'encoche
    private var chute: SKShapeNode?
    private var chuteV: CGFloat = 0
    private var chuteRebonds = 0
    private var chuteFin: Double?

    private enum Genre { case cloche, pluie }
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
        /// La pluie : son ombre sur le Dock, qui grandit à mesure qu'elle tombe (d'une hauteur `depuis`).
        var ombre: SKShapeNode?
        var depuis: CGFloat = 0
        init(_ n: SKSpriteNode, _ g: Genre, _ v: CGVector, _ r: CGFloat, _ s: CGFloat, vie: Int) {
            noeud = n; genre = g; self.v = v; rayon = r; spin = s; self.vie = vie
        }
    }
    private var projectiles: [Projectile] = []

    private enum Contenu { case membre, plusUn, boost(Boost) }
    private final class Bonus {
        let noeud: SKSpriteNode
        let x: CGFloat
        let contenu: Contenu
        var t: Double = 0
        init(_ n: SKSpriteNode, _ x: CGFloat, _ c: Contenu) { noeud = n; self.x = x; contenu = c }
    }
    private var bonus: Bonus?
    /// Pour la vitrine : le prochain bonus, imposé.
    private var bonusImpose: Contenu?
    private var avantBonus: Double = 9
    private var eclats: [(SKShapeNode, Double)] = []
    private var differes: [(Double, () -> Void)] = []

    // MARK: Ce qu'on lit
    private let aide = SKLabelNode()
    private let bulle = SKLabelNode()
    private var bulleJusqua: Double = 0

    private let rouge = NSColor(srgbRed: 1, green: 0.30, blue: 0.24, alpha: 1)
    private let or = NSColor(srgbRed: 1, green: 0.8, blue: 0.25, alpha: 1)
    private let orange = NSColor(srgbRed: 1, green: 0.48, blue: 0.12, alpha: 1)
    /// Le bleu du système (systemBlue, sombre : #0A84FF) : ce qui est à reprendre, les bonus et le membre perdu (Erwan,
    /// 24/10 : le cercle des bonus « blury », « je testerais bien en bleu couleur OS »).
    private let bleu = NSColor(srgbRed: 10 / 255, green: 132 / 255, blue: 1, alpha: 1)

    /// `accueil` : la partie attend « Jouer » (le monstre guette déjà) ; sinon elle commence aussitôt (Rejouer, captures).
    init(bureau: Bureau, accueil: Bool = false) {
        self.bureau = bureau
        phase = accueil ? .accueil : .montage
        apparition = bureau.vraie ? 1 : 0
        k = max(1, min(2.2, bureau.taille.width / 1600))
        ks = min(1.5, k)
        heros = Heros(echelle: ks * 1.3)
        // le Dock (à peu près : le Finder, tes apps, le séparateur, les téléchargements, la corbeille)
        let reglages = UserDefaults(suiteName: "com.apple.dock")
        let tuile = Vitrine.tuile ?? CGFloat(reglages?.double(forKey: "tilesize") ?? 0)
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
        annonce.strokeColor = rouge
        annonce.lineWidth = 3 * ks
        annonce.lineCap = .round
        annonce.zPosition = 24
        addChild(annonce)
        jauge.strokeColor = .clear
        jauge.zPosition = 31
        addChild(jauge)
        // tes curseurs en main, sous tes pieds
        for _ in 0..<5 {
            let c = SKSpriteNode(texture: texCurseur, size: CGSize(width: 9 * ks, height: 14.5 * ks))
            c.zPosition = 31
            c.isHidden = true
            addChild(c)
            icCurseurs.append(c)
        }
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
        etiquette(aide, 18, .bold)
        aide.text = Clavier.aide + ", puis va le reprendre    échap  menu"
        aide.position = CGPoint(x: size.width / 2, y: sol + heros.hauteur + 90 * ks)
        etiquette(bulle, 16, .heavy)
        bulle.isHidden = true
        for l in [aide, bulle] { addChild(l) }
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

    /// Un mot au-dessus de la tête (un bonus ramassé, un membre rattrapé).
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

    /// Pour la capture : jusqu'à la fin de la partie, puis encore `apres` secondes (pour voir l'animation de fin).
    func simulerFin(apres: Double) {
        var t = 0.0
        while phase != .gagne && phase != .perdu && t < 600 { avancer(1 / 60); t += 1 / 60 }
        simuler(apres)
    }

    /// Pour la capture : un robot qui ne fait rien (pour voir la défaite).
    var robotPassif = false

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
        case .accueil:
            // il guette déjà sous l'encoche ; le héros est encore dans le Dock
            if !bureau.vraie { apparition = min(1, apparition + CGFloat(dt / 0.6)) }
            guet = min(1, guet + CGFloat(dt / 0.6))
        case .montage:
            monter()
            if !bureau.vraie { apparition = min(1, apparition + CGFloat(dt / 0.6)) }
            if phaseDepuis > 2.1 { changer(.eveil) }
        case .eveil:
            heros.poser(marche: 0, enLAir: false)
            // il ouvre les yeux sous l'encoche, puis il sort
            guet = min(1, guet + CGFloat(dt / 0.4))
            if phaseDepuis > 0.9 { sortie = min(1, sortie + CGFloat(dt / 0.6)) }
            if phaseDepuis > 1.7 { changer(.combat); etat = .dehors; etatDepuis = 0; dureeEtat = 2.6 }
        case .combat:
            extrasAvance()
            piloter(dt)
            monstre(dt)
            bonusDuDock(dt)
        case .gagne:
            chuteAvance(dt)
            piloter(dt)
            signalerFin()
        case .perdu:
            // il reste dehors, content de lui
            sortie = min(1, sortie + CGFloat(dt / 0.5))
            ouverture += (0.35 - ouverture) * CGFloat(min(1, dt * 6))
            corbeilleAvance(dt)
            signalerFin()
        }
        curseursVolent(dt)
        projectilesVolent(dt)
        membresTombent(dt)
        eclats = eclats.compactMap { (n, t) in
            let t2 = t + dt
            n.setScale(1 + CGFloat(t2) * 6)
            n.alpha = CGFloat(max(0, 1 - t2 / 0.3))
            if t2 > 0.3 { n.removeFromParent(); return nil }
            return (n, t2)
        }
        papiers = papiers.compactMap { (n, v, t) in
            var v = v
            let t2 = t + dt
            v.dy -= g * CGFloat(dt)
            n.position = CGPoint(x: n.position.x + v.dx * CGFloat(dt), y: max(sol + 4 * ks, n.position.y + v.dy * CGFloat(dt)))
            n.alpha = CGFloat(max(0, 1 - (t2 - 0.7) / 0.4))
            if t2 > 1.1 { n.removeFromParent(); return nil }
            return (n, v, t2)
        }
        chair(dt)
        dessinerMonstre()
        dessinerCurseurs()
        aide.alpha = phase == .combat ? CGFloat(max(0, min(1, (8 - phaseDepuis) / 1.5))) : 0
        bulle.position = CGPoint(x: hx, y: hy + heros.taille + 30 * ks)
        if temps > bulleJusqua { bulle.isHidden = true }
    }

    private func changer(_ p: Phase) { phase = p; phaseDepuis = 0 }

    /// « Jouer » : le héros sort du Dock.
    func demarrer() {
        guard phase == .accueil else { return }
        debut = temps
        changer(.montage)
    }

    private func signalerFin() {
        // le menu vient quand l'animation de fin est jouée
        guard !finSignalee, phaseDepuis > (phase == .gagne ? 3 : 2.7) else { return }
        finSignalee = true
        finie?()
    }

    /// Le résultat, pour le menu de fin.
    var bilan: String {
        let t = Int((fin ?? temps) - debut)
        let duree = t >= 60 ? "\(t / 60) min \(String(format: "%02d", t % 60))" : "\(t) s"
        return phase == .gagne ? "Encoche libérée en \(duree)" : "À la corbeille, après \(duree) de combat"
    }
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

    // MARK: Le héros : bouger, sauter, lancer

    private func piloter(_ dt: Double) {
        var voulu: CGFloat = 0
        var saute = !touches.isDisjoint(with: Clavier.haut)
        var tire = touches.contains(Clavier.espace)
        if robot { (voulu, saute, tire) = pilote() }
        else {
            if !touches.isDisjoint(with: Clavier.gauche) { voulu -= 1 }
            if !touches.isDisjoint(with: Clavier.droite) { voulu += 1 }
        }
        if phase != .combat { saute = false; tire = false }
        // sans jambes, il se traîne sur le Dock
        let tasse = heros.sansJambes
        let vitesse = 560 * ks * (tasse ? 0.65 : 1)
        hvx += (voulu * vitesse - hvx) * CGFloat(min(1, dt * 12))
        // le Dock est ta base : tu n'en sors pas
        hx = max(dockMin + 24 * ks, min(dockMax - 24 * ks, hx + hvx * CGFloat(dt)))
        if auSol, saute { hvy = 1000 * ks * (tasse ? 0.8 : 1); auSol = false }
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
        feu(tire, dt)
    }

    /// D'où part ce qu'il lance : sa main (s'il a encore un bras), sinon le haut de sa tête.
    private func main() -> CGPoint {
        for p in [Heros.Partie.brasD, .brasG] {
            if let n = heros.morceaux[p], n.parent === heros.racine {
                let m = heros.racine.convert(n.position, to: self)
                return CGPoint(x: m.x, y: m.y + n.size.height * 0.4)
            }
        }
        return CGPoint(x: hx, y: hy + heros.taille)
    }

    /// Espace : un curseur, s'il en a en main, tel que le boost du moment le change.
    private func feu(_ tire: Bool, _ dt: Double) {
        let aCharges = boost == .roue || boost == .bazooka
        if aCharges ? charges <= 0 : (boost != .aucun && temps > boostJusqua) { boost = .aucun }
        rechargement -= dt
        dessinerJauge()
        guard tire, rechargement <= 0, phase == .combat, enMain > 0 else { return }
        rechargement = 0.2
        enMain -= 1
        let depart = main()
        let v = CGVector(dx: hvx * 0.12, dy: 1700)
        switch boost {
        case .aucun: lancerCurseur(.normal, depuis: depart, v)
        case .geant: lancerCurseur(.geant, depuis: depart, v)
        case .viseur: lancerCurseur(.viseur, depuis: depart, v)
        case .roue:
            // un frisbee qui ondule en tournant, mais lancé droit : c'est à toi de viser (Erwan : la roue et le viseur se
            // ressemblaient, tous deux allaient le chercher ; le viseur vise pour toi, la roue, c'est le coup d'adresse)
            charges -= 1
            rouesLancees += 1
            lancerCurseur(.roue, depuis: depart, CGVector(dx: v.dx, dy: 1250))
        case .bazooka:
            // le bonus ++ : il part lentement, accélère comme une roquette, et explose
            charges -= 1
            lancerCurseur(.bazooka, depuis: depart, CGVector(dx: v.dx * 0.5, dy: 600))
        }
    }

    private func lancerCurseur(_ s: Sorte, depuis p: CGPoint, _ v: CGVector) {
        let echelle: CGFloat = s == .geant ? 2.2 : (s == .bazooka ? 1.6 : 1)
        let taille = s == .roue ? CGSize(width: 40 * ks, height: 40 * ks)
            : CGSize(width: tailleCurseur.width * echelle, height: tailleCurseur.height * echelle)
        let n = SKSpriteNode(texture: s == .roue ? texRoue : texCurseur, size: taille)
        n.position = p
        n.zPosition = 28
        if s == .bazooka { n.color = orange; n.colorBlendFactor = 0.6 }
        addChild(n)
        let c = Curseur(n, v, s, taille)
        orienter(c)
        lances.append(c)
    }

    /// Une app touchée : elle éclate.
    private func casser(_ p: Projectile) {
        p.casse = 0
        eclat(p.noeud.position, .white)
    }

    /// Sous ses pieds : ses curseurs (pleins en main, pâles quand ils sont partis) et la jauge du boost.
    private func dessinerCurseurs() {
        let ecart = 12 * ks
        for (i, ic) in icCurseurs.enumerated() {
            ic.isHidden = i >= possedes || phase != .combat
            ic.alpha = i < enMain ? 1 : 0.28
            ic.position = CGPoint(x: hx + (CGFloat(i) - CGFloat(possedes - 1) / 2) * ecart, y: hy - 13 * ks)
            // les curseurs en plus, dorés ; ils clignotent leurs 3 dernières secondes
            let k = i - (possedes - extras.count)
            if k >= 0, k < extras.count {
                ic.color = or
                ic.colorBlendFactor = 0.7
                if extras[k] - temps < 3, Int(temps * 8) % 2 == 0 { ic.alpha *= 0.3 }
            } else {
                ic.colorBlendFactor = 0
            }
        }
    }

    private func dessinerJauge() {
        guard boost != .aucun, phase == .combat else { jauge.path = nil; return }
        let reste = boost == .roue || boost == .bazooka ? CGFloat(charges) / CGFloat(max(1, chargesMax))
            : CGFloat(max(0, (boostJusqua - temps) / boostDuree))
        let w = 70 * ks, h = 5 * ks
        jauge.path = CGPath(roundedRect: CGRect(x: hx - w / 2, y: hy - 28 * ks, width: max(h, w * reste), height: h),
                            cornerWidth: h / 2, cornerHeight: h / 2, transform: nil)
        jauge.fillColor = boost == .roue ? or : (boost == .bazooka ? orange : .white)
    }

    /// Le curseur file pointe devant ; la roue tourne sur elle-même.
    private func orienter(_ c: Curseur) {
        if c.sorte == .roue { c.noeud.zRotation -= 0.2; return }
        c.noeud.zRotation = atan2(c.v.dy, c.v.dx) - SceneJeu.angleCurseur
    }

    /// La pointe du curseur, relative à son centre, une fois tourné (le centre, pour la roue).
    private func pointe(_ c: Curseur) -> CGPoint {
        guard c.sorte != .roue else { return .zero }
        let px = -c.taille.width * 0.423, py = c.taille.height * 0.452
        let a = c.noeud.zRotation
        return CGPoint(x: px * cos(a) - py * sin(a), y: px * sin(a) + py * cos(a))
    }

    /// Où un curseur va se planter dans le Dock.
    private func atterrissage(_ c: Curseur) -> CGFloat {
        guard c.etat == .retombe else { return c.noeud.position.x }
        let gs = 2400 * ks
        let y = c.noeud.position.y - (sol + c.taille.height * 0.45)
        let t = (c.v.dy + (c.v.dy * c.v.dy + 2 * gs * max(0, y)).squareRoot()) / gs
        return c.noeud.position.x + c.v.dx * t
    }

    /// La démo et la capture : il esquive ce qui tombe et saute le rayon ; il va rechercher ses membres, ses curseurs
    /// quand il n'en a plus en main, les bonus ; il se place sous le monstre quand il sort, et lance.
    private func pilote() -> (CGFloat, Bool, Bool) {
        if robotPassif { return (0, false, false) }
        let cx = bureau.encoche.midX
        var cible = cx + CGFloat(sin(temps * 0.7)) * 90
        if let b = bonus { cible = b.x }
        let aReprendre = lances.filter { $0.etat == .retombe || $0.etat == .plante }
        if enMain == 0 || (sortie < 0.3 && enMain < possedes),
           let c = aReprendre.min(by: { abs(atterrissage($0) - hx) < abs(atterrissage($1) - hx) }) {
            cible = atterrissage(c)
        }
        if let t = tombes.min(by: { abs($0.noeud.position.x - hx) < abs($1.noeud.position.x - hx) }) { cible = t.noeud.position.x }
        // un temps de réaction humain : il ne voit une app qu'au bout de 0,3 s
        var saute = false, fuite: CGFloat = 0, menace = false
        for p in projectiles where p.casse == nil && p.t > 0.3 {
            let pos = p.noeud.position
            let t = max(0.05, (pos.y - sol) / max(60, -p.v.dy))
            let ou = pos.x + p.v.dx * t
            if t < 1.0, abs(hx - ou) < 110 * ks { fuite += (hx >= ou ? 1 : -1) }
            if abs(pos.x - hx) < 70 * ks, pos.y > hy + heros.taille { menace = true }
        }
        if fuite != 0 { cible = hx + fuite * 300 }
        // la pluie : il lit les ombres et file dans le trou le plus proche
        let colonnes = projectiles.filter { $0.genre == .pluie && $0.casse == nil }.map { $0.noeud.position.x }.sorted()
        if colonnes.count > 1 {
            var meilleur: CGFloat?
            for (a, b) in zip(colonnes, colonnes.dropFirst()) where b - a > 100 * ks {
                let m = (a + b) / 2
                if meilleur == nil || abs(m - hx) < abs(meilleur! - hx) { meilleur = m }
            }
            if let m = meilleur { cible = m }
        }
        if let rx = rayonX, abs(rx - hx) < 170 * ks, (rx - hx) * rayonSens < 0 { saute = true }
        let dessous = abs(hx - cx) < 60 * ks
        let tire: Bool
        switch boost {
        case .viseur: tire = enMain > 0 && (sortie > 0.6 || menace)
        case .roue: tire = enMain > 0 && dessous && sortie > 0.7 && gele <= 0
        case .bazooka: tire = enMain > 0 && dessous && sortie > 0.8
        default: tire = enMain > 0 && ((dessous && sortie > 0.6) || menace)
        }
        return (max(-1, min(1, (cible - hx) / 60)), saute, tire)
    }

    // MARK: Tes curseurs en vol

    /// Un curseur rebondit (sur lui, sur une app, sur la barre des menus) et retombe sur le Dock, en `x`. Lancé avec le
    /// viseur, il te revient tout seul ; la roue redevient un curseur.
    private func retomber(_ c: Curseur, vers x: CGFloat) {
        c.t = 0
        switch c.sorte {
        case .viseur:
            c.etat = .revient
            return
        case .roue, .bazooka:
            c.sorte = .normal
            c.taille = tailleCurseur
            c.noeud.texture = texCurseur
            c.noeud.size = tailleCurseur
            c.noeud.colorBlendFactor = 0
        default:
            break
        }
        let gs = 2400 * ks
        let p = c.noeud.position
        let cible = max(dockMin + 30 * ks, min(dockMax - 30 * ks, x))
        let yFin = sol + c.taille.height * 0.45
        let duree = max(0.5, (2 * max(0, p.y - yFin) / gs).squareRoot() * 1.15)
        c.v = CGVector(dx: (cible - p.x) / duree, dy: (yFin - p.y + 0.5 * gs * duree * duree) / duree)
        c.etat = .retombe
    }

    /// Le bazooka explose : toutes ses apps alentour cassées ; s'il est dans le souffle (et dehors), 5 coups d'un coup.
    private func exploser(_ p: CGPoint, bas: CGFloat, cx: CGFloat, demi: CGFloat) {
        let souffle = 200 * ks
        eclat(p, orange, rayon: 60 * ks, epaisseur: 5 * ks)
        eclat(p, .white, rayon: 30 * ks, epaisseur: 3 * ks)
        for app in projectiles where app.casse == nil && hypot(app.noeud.position.x - p.x, app.noeud.position.y - p.y) < souffle {
            casser(app)
        }
        let lui = CGPoint(x: max(cx - demi, min(cx + demi, p.x)), y: bas + 10 * ks)
        if sortie > 0.6, hypot(lui.x - p.x, lui.y - p.y) < souffle {
            pv -= 5
            blesse = 0.4
            if gele <= 0 { coupsCetteSortie += 2 }
            if pv <= 0 { gagner() }
        }
    }

    /// Là où il te renvoie tes curseurs : loin de toi, pour que tu coures.
    private func loinDeToi() -> CGFloat {
        let a = dockMin + 40 * ks, b = dockMax - 40 * ks
        for _ in 0..<8 {
            let x = CGFloat.random(in: a...b)
            if abs(x - hx) > 260 * ks { return x }
        }
        return hx > (a + b) / 2 ? a : b
    }

    private func curseursVolent(_ dt: Double) {
        let (_, bas, _, demi) = geometrie()
        let cx = bureau.encoche.midX
        let visee = CGPoint(x: cx, y: bas + 14 * ks)
        let gs = 2400 * ks
        let mains = CGRect(x: hx - 34 * ks, y: hy, width: 68 * ks, height: heros.taille + 10 * ks)
        lances.removeAll { c in
            c.t += dt
            switch c.etat {
            case .monte:
                // avec le viseur, il va chercher le monstre s'il est dehors, sinon l'app la plus proche au-dessus de lui
                if c.sorte == .viseur, phase == .combat {
                    let ici = c.noeud.position
                    var cible: CGPoint? = sortie > 0.6 ? visee : nil
                    if cible == nil {
                        cible = projectiles.filter { $0.casse == nil && $0.noeud.position.y > ici.y }
                            .min { hypot($0.noeud.position.x - ici.x, $0.noeud.position.y - ici.y)
                                < hypot($1.noeud.position.x - ici.x, $1.noeud.position.y - ici.y) }?.noeud.position
                    }
                    if let cb = cible {
                        var a = atan2(c.v.dy, c.v.dx)
                        var d = atan2(cb.y - ici.y, cb.x - ici.x) - a
                        while d > .pi { d -= 2 * .pi }
                        while d < -.pi { d += 2 * .pi }
                        a += max(-7 * CGFloat(dt), min(7 * CGFloat(dt), d))
                        c.v = CGVector(dx: cos(a) * 1500, dy: sin(a) * 1500)
                    }
                    if c.t > 2.2 { c.etat = .revient }
                }
                if c.sorte == .bazooka {
                    // la roquette accélère et fume
                    c.v.dy = min(2300, c.v.dy + 2600 * CGFloat(dt))
                    if Int(c.t * 30) != Int((c.t - dt) * 30) {
                        eclat(CGPoint(x: c.noeud.position.x, y: c.noeud.position.y - c.taille.height * 0.5), orange)
                    }
                }
                if c.sorte == .roue {
                    // le frisbee ondule de part et d'autre de sa ligne, sans jamais la quitter
                    c.v.dx += CGFloat(cos(c.t * 9)) * 9 * 60 * ks * CGFloat(dt)
                }
                c.noeud.position.x += c.v.dx * CGFloat(dt)
                c.noeud.position.y += c.v.dy * CGFloat(dt)
                orienter(c)
                let po = pointe(c)
                let p = CGPoint(x: c.noeud.position.x + po.x, y: c.noeud.position.y + po.y)
                // le bazooka explose au premier contact : lui, une de ses apps, ou la barre des menus
                if c.sorte == .bazooka, phase == .combat {
                    let surLui = p.y >= bas + 4 && abs(p.x - cx) < demi * 1.1
                    let surApp = projectiles.contains { $0.casse == nil && $0.t < 5.6
                        && hypot($0.noeud.position.x - p.x, $0.noeud.position.y - p.y) < $0.rayon + 20 * ks }
                    if surLui || surApp || p.y > bureau.encoche.minY - 6 {
                        exploser(p, bas: bas, cx: cx, demi: demi)
                        retomber(c, vers: surLui ? loinDeToi() : p.x + CGFloat.random(in: -120...120) * ks)
                        return false
                    }
                }
                if phase == .combat {
                    // ses apps : cassées (les grosses en deux coups, d'un seul par le curseur géant) ; la roue passe au
                    // travers, les autres retombent près de là
                    let portee = (c.sorte == .geant ? 30 : (c.sorte == .roue ? 16 : 12)) * ks
                    for app in projectiles where app.casse == nil && app.t < 5.6
                        && hypot(app.noeud.position.x - p.x, app.noeud.position.y - p.y) < app.rayon + portee {
                        app.vie -= c.sorte == .geant || c.sorte == .roue ? 9 : 1
                        if app.vie <= 0 { casser(app) } else { app.noeud.colorBlendFactor = 0.85; eclat(p, .white) }
                        if c.sorte != .roue { retomber(c, vers: p.x + CGFloat.random(in: -120...120) * ks); return false }
                    }
                    // lui : touché s'il est dehors ; dans tous les cas, il te le renvoie loin de toi
                    if p.y >= bas + 4, abs(p.x - cx) < demi * 0.95 + (c.sorte == .geant ? 20 * ks : 0) {
                        if sortie > 0.6 {
                            if rayonCharge > 0 {
                                // touché pendant qu'il charge : aveuglé, pas de rayon
                                rayonCharge = 0
                                annonce.path = nil
                                dire("Aveuglé !", or, pendant: 1.2)
                            }
                            pv -= c.sorte == .geant ? 3 : (c.sorte == .roue ? 2 : 1)
                            blesse = 0.1
                            if gele <= 0 { coupsCetteSortie += 1 }
                            eclat(p, c.sorte == .roue ? or : rouge)
                            if c.sorte == .roue { geler(); rouesQuiTouchent += 1 }
                            if pv <= 0 { gagner() }
                        } else {
                            eclat(CGPoint(x: p.x, y: bas), .white)
                        }
                        retomber(c, vers: loinDeToi())
                        return false
                    }
                }
                // raté : il cogne la barre des menus et retombe à peu près d'où il est parti
                if p.y > bureau.encoche.minY - 6 { retomber(c, vers: p.x + CGFloat.random(in: -60...60) * ks); return false }
            case .retombe:
                c.v.dy -= gs * CGFloat(dt)
                c.noeud.position.x += c.v.dx * CGFloat(dt)
                c.noeud.position.y += c.v.dy * CGFloat(dt)
                orienter(c)
                // rattrapé au vol
                if phase == .combat, c.t > 0.2, mains.contains(c.noeud.position) {
                    rendre(c.noeud.position)
                    c.noeud.removeFromParent()
                    return true
                }
                // il se plante dans le Dock, par la pointe
                let po = pointe(c)
                if c.v.dy < 0, c.noeud.position.y + po.y <= sol + 2 * ks {
                    c.noeud.position.y = sol - 3 * ks - po.y
                    c.v = .zero
                    c.etat = .plante
                    c.t = 0
                }
            case .plante:
                // planté dans le Dock, il vibre un instant ; passe dessus pour le reprendre
                c.noeud.position.x += CGFloat(sin(c.t * 70) * max(0, 1 - c.t * 4)) * 1.5 * ks
                if phase == .combat, abs(hx - c.noeud.position.x) < 36 * ks + c.taille.width * 0.3, hy < sol + 80 * ks {
                    rendre(c.noeud.position)
                    c.noeud.removeFromParent()
                    return true
                }
            case .revient:
                // le viseur : il te revient tout seul, droit dans ta main
                let m = main()
                let d = CGVector(dx: m.x - c.noeud.position.x, dy: m.y - c.noeud.position.y)
                let l = max(1, hypot(d.dx, d.dy))
                if l < 40 * ks {
                    rendre(c.noeud.position)
                    c.noeud.removeFromParent()
                    return true
                }
                c.v = CGVector(dx: d.dx / l * 1600, dy: d.dy / l * 1600)
                c.noeud.position.x += c.v.dx * CGFloat(dt)
                c.noeud.position.y += c.v.dy * CGFloat(dt)
                orienter(c)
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
            if etatDepuis > dureeEtat || coupsCetteSortie >= 4 + colere, rayonX == nil, rayonCharge <= 0 {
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
        // pendant la pluie, il ne lance rien d'autre (Erwan : « on a le sentiment que c'est impossible à éviter »)
        let pluie = projectiles.contains { $0.genre == .pluie && $0.casse == nil }
        guard avantAttaque <= 0, rayonX == nil, rayonCharge <= 0, !pluie else { return }
        avantAttaque = [1.15, 0.98, 0.9][colere - 1] * niveau.rythme
        var tirages: [(Int, Double)] = [(0, 3), (1, tombes.isEmpty ? 1.6 : 4)]
        // et il ne la déclenche pas avec des apps encore en vol
        let enVol = projectiles.contains { $0.casse == nil && $0.t < 5.6 }
        if colere >= 2, !enVol { tirages += [(2, 1.4)] }
        if colere >= 3 { tirages += [(3, 1.1)] }
        var r = Double.random(in: 0..<tirages.reduce(0) { $0 + $1.1 })
        var choix = 0
        for (c, w) in tirages { r -= w; if r < 0 { choix = c; break } }
        switch choix {
        case 0:
            // en cloche, sur toi : la première là où tu vas, les autres autour (deux apps, puis trois)
            for n in 0...min(colere, 2) {
                differer(Double(n) * 0.2) { [weak self] in
                    guard let self else { return }
                    let vise = n == 0 ? self.hx + self.hvx * 0.7 : self.hx + CGFloat.random(in: -160...160) * self.ks
                    self.cloche(vers: vise)
                }
            }
        case 1:
            // sur ce que tu as laissé sur le Dock (un membre perdu, tes curseurs) : aller les chercher devient un risque
            let x = tombes.randomElement()?.noeud.position.x
                ?? lances.filter { $0.etat == .retombe || $0.etat == .plante }.randomElement().map { atterrissage($0) } ?? hx
            cloche(vers: x)
        case 2:
            // une pluie d'icônes en colonnes autour de toi, avec un trou pour passer : leurs ombres sur le Dock le montrent
            let pas = 62 * ks
            let n = 9 + 2 * colere
            let x0 = max(dockMin + 20 * ks, min(dockMax - 20 * ks - CGFloat(n - 1) * pas, hx - CGFloat(n - 1) / 2 * pas))
            let trou = Int.random(in: 1...(n - 3))
            for i in 0..<n where i != trou && i != trou + 1 {
                let x = x0 + CGFloat(i) * pas
                differer(Double.random(in: 0...0.2)) { [weak self] in
                    guard let self, self.phase == .combat else { return }
                    let haut = self.size.height - self.bureau.barreMenus - 10
                    let p = self.lancer(.pluie, depuis: CGPoint(x: x, y: haut), v: CGVector(dx: 0, dy: -110 * self.ks), taille: 30 * self.ks)
                    p.depuis = haut
                    let o = SKShapeNode(ellipseOf: CGSize(width: 40 * self.ks, height: 10 * self.ks))
                    o.fillColor = NSColor.black.withAlphaComponent(0.55)
                    o.strokeColor = .clear
                    o.position = CGPoint(x: x, y: self.sol + 3 * self.ks)
                    o.zPosition = 25
                    o.setScale(0.2)
                    self.addChild(o)
                    p.ombre = o
                }
            }
            avantAttaque = 1.4 * niveau.rythme
        default:
            // furieux : ses yeux chargent, puis le rayon balaie le Dock ; il faut le sauter. Il part du bord le plus
            // loin de toi, pour qu'on le voie venir (Erwan : « dommage qu'il soit inéluctable ») ; pendant la charge, un
            // curseur dans la tête l'aveugle et l'annule
            rayonCharge = niveau.charge
            rayonSens = hx > bureau.encoche.midX ? 1 : -1
            avantAttaque = 2.6 * niveau.rythme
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
        if genre == .cloche, phase == .combat { elanV += 9 }   // il se jette en avant en crachant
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
        let corpsHeros = CGRect(x: hx - 22 * ks, y: hy, width: 44 * ks, height: heros.taille * 0.95)
        projectiles.removeAll { p in
            p.t += dt
            // cassée : elle éclate
            if let c = p.casse {
                let c2 = c + dt
                p.casse = c2
                p.noeud.setScale(1 + CGFloat(c2) * 3)
                p.noeud.alpha = max(0, 1 - CGFloat(c2 / 0.16))
                p.ombre?.removeFromParent()
                if c2 > 0.16 { p.noeud.removeFromParent(); return true }
                return false
            }
            p.noeud.colorBlendFactor = max(0, p.noeud.colorBlendFactor - CGFloat(dt) * 5)
            p.v.dy -= gp * CGFloat(dt)
            p.noeud.position.x += p.v.dx * CGFloat(dt)
            p.noeud.position.y += p.v.dy * CGFloat(dt)
            p.noeud.zRotation += p.spin * CGFloat(dt)
            // la pluie : son ombre grandit à mesure qu'elle tombe ; elle s'écrase sur le Dock
            if let o = p.ombre {
                let u = 1 - max(0, min(1, (p.noeud.position.y - sol) / max(1, p.depuis - sol)))
                o.setScale(0.2 + 0.8 * u)
                o.alpha = 0.35 + 0.65 * u
            }
            if p.genre == .pluie, p.noeud.position.y - p.rayon < sol {
                p.ombre?.removeFromParent()
                casser(p)
                return false
            }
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
            // une zone de touche juste : ce qu'on a esquivé de justesse est esquivé
            if phase == .combat, p.t < 5.6, corpsHeros.insetBy(dx: -p.rayon * 0.3, dy: -p.rayon * 0.3).contains(p.noeud.position) {
                touche(depuis: p.noeud.position)
                eclat(p.noeud.position, rouge)
                p.noeud.removeFromParent()
                p.ombre?.removeFromParent()
                return true
            }
            return false
        }
    }

    /// L'annonce du rayon, pendant la charge : une ligne pointillée sur le Dock qui palpite, et des chevrons au bord d'où
    /// il partira, tournés vers toi.
    private func annoncer() {
        guard rayonCharge > 0, phase == .combat else { annonce.path = nil; return }
        let y = sol + 4 * ks
        let p = CGMutablePath()
        p.move(to: CGPoint(x: dockMin, y: y))
        p.addLine(to: CGPoint(x: dockMax, y: y))
        let ligne = p.copy(dashingWithPhase: CGFloat(temps) * 60 * rayonSens * -1, lengths: [10 * ks, 9 * ks])
        let tout = CGMutablePath()
        tout.addPath(ligne)
        let depart = rayonSens > 0 ? dockMin : dockMax
        for i in 0..<3 {
            let x = depart + rayonSens * CGFloat(i + 1) * 22 * ks
            tout.move(to: CGPoint(x: x - rayonSens * 10 * ks, y: y + 12 * ks))
            tout.addLine(to: CGPoint(x: x, y: y))
            tout.addLine(to: CGPoint(x: x - rayonSens * 10 * ks, y: y - 12 * ks))
        }
        annonce.path = tout
        annonce.alpha = 0.55 + 0.45 * abs(sin(CGFloat(temps) * 14))
    }

    private func rayonAvance(_ dt: Double) {
        let (_, _, g0, _) = geometrie()
        if rayonCharge > 0 {
            rayonCharge -= dt
            if rayonCharge <= 0 { rayonX = rayonSens > 0 ? dockMin - 40 : dockMax + 40 }
        }
        annoncer()
        guard var x = rayonX else { rayon.path = nil; return }
        // assez lent pour le voir venir ; un saut reste 0,67 s au-dessus, il passe ta place en moins de 0,07 s
        x += rayonSens * 800 * ks * CGFloat(dt)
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

    /// De temps en temps, un bonus rebondit sur ton Dock (comme une app qui réclame ton attention) : un curseur avec le
    /// dessin de son pouvoir, ou une app de rechange pour un membre ; passe dessus.
    private func bonusDuDock(_ dt: Double) {
        if let b = bonus {
            b.t += dt
            // les rebonds du Dock : de plus en plus bas
            let saut = abs(sin(CGFloat(b.t) * 5.5)) * 46 * ks * CGFloat(max(0.35, 1 - b.t / 9))
            b.noeud.position = CGPoint(x: b.x, y: sol + b.noeud.size.height * 0.5 + saut)
            b.noeud.childNode(withName: "tourne")?.zRotation -= CGFloat(dt) * 2
            b.noeud.childNode(withName: "roue")?.zRotation -= CGFloat(dt) * 7
            b.noeud.childNode(withName: "pouls")?.alpha = 0.6 + 0.4 * sin(CGFloat(b.t) * 7.8)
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
        avantBonus = Double.random(in: niveau.bonus)
        let rang = Int.random(in: 1...max(1, icones.count))
        let x = max(dockMin + 40 * ks, min(dockMax - 40 * ks, xDock(rang)))
        guard abs(x - hx) > 160 * ks else { avantBonus = bonusImpose == nil ? 1 : 0; return }
        // un membre s'il t'en manque, un curseur de plus (jusqu'à 5), sinon un boost de tes curseurs
        let contenu: Contenu
        if let c = bonusImpose { contenu = c; bonusImpose = nil }
        else if heros.manque, Double.random(in: 0...1) < 0.4 { contenu = .membre }
        else if possedes < 5, Double.random(in: 0...1) < 0.3 { contenu = .plusUn }
        else {
            // le bazooka, le bonus ++, est plus rare
            let tirage: [(Boost, Double)] = [(.geant, 1), (.viseur, 1), (.roue, 1), (.bazooka, 0.6)]
            var r = Double.random(in: 0..<tirage.reduce(0) { $0 + $1.1 })
            var b = Boost.geant
            for (t, w) in tirage { r -= w; if r < 0 { b = t; break } }
            contenu = .boost(b)
        }
        // un boost ou un curseur de plus : le curseur lui-même, avec le dessin de son pouvoir (Erwan : « au lieu de
        // ressembler à des apps, ça devrait être directement les curseurs ») ; ses apps à lui sont des projectiles, on ne
        // les confond plus. Le membre de rechange : la place vide en pointillés, comme sur le héros, avec un « + ».
        let n: SKSpriteNode
        if case .membre = contenu { n = membreBonus() } else { n = curseurBonus(contenu) }
        n.zPosition = 29
        let rh = max(30 * ks, hypot(n.size.width, n.size.height) * 0.5 + 6 * ks)
        // net, sans lueur ; bordé de sombre pour se lire sur tous les fonds (un bleu sur un bureau bleu)
        let halo = SKShapeNode(circleOfRadius: rh)
        halo.strokeColor = bleu
        halo.lineWidth = 3 * ks
        halo.zPosition = -1
        let bordure = SKShapeNode(circleOfRadius: rh)
        bordure.strokeColor = NSColor(white: 0, alpha: 0.22)
        bordure.lineWidth = 5 * ks
        bordure.zPosition = -0.1
        halo.addChild(bordure)
        n.addChild(halo)
        let rt = rh + 7 * ks
        let tourne = SKShapeNode(path: CGPath(ellipseIn: CGRect(x: -rt, y: -rt, width: 2 * rt, height: 2 * rt), transform: nil)
            .copy(dashingWithPhase: 0, lengths: [7 * ks, 6 * ks]))
        tourne.strokeColor = bleu
        tourne.lineWidth = 2 * ks
        tourne.zPosition = -1
        tourne.name = "tourne"
        n.addChild(tourne)
        addChild(n)
        bonus = Bonus(n, x, contenu)
    }

    /// Pour la vitrine (Vitrine.swift) : ce bonus apparaît sur le Dock, tout de suite (geant, viseur, roue, bazooka,
    /// plus, membre).
    func poserBonus(_ nom: String) {
        let b: Boost? = ["geant": .geant, "viseur": .viseur, "roue": .roue, "bazooka": .bazooka][nom]
        bonusImpose = b.map { .boost($0) } ?? (nom == "membre" ? .membre : .plusUn)
        bonus?.noeud.removeFromParent()
        bonus = nil
        avantBonus = 0
    }

    /// Pour la vitrine (Vitrine.swift) : ce boost, tout de suite, comme s'il venait d'être ramassé.
    func offrir(_ nom: String) {
        let b: Boost? = ["geant": .geant, "viseur": .viseur, "roue": .roue, "bazooka": .bazooka][nom]
        if let b { ramasser(.boost(b)) }
    }

    private func ramasser(_ c: Contenu) {
        switch c {
        case .membre:
            if heros.reparer() != nil { dire("Un membre de rechange !", or) } else { ramasser(.plusUn) }
        case .plusUn:
            guard possedes < 5 else { ramasser(.boost(.viseur)); return }
            possedes += 1
            enMain += 1
            extras.append(temps + dureeExtra)
            dire("Un curseur de plus, 15 s !", or)
        case .boost(let b):
            // le même boost une deuxième fois : il dure plus longtemps (la roue : deux lancers de plus)
            if b == .roue || b == .bazooka {
                // la roue : 3 lancers ; le bazooka, le bonus ++ : 2 roquettes
                charges = boost == b ? charges + (b == .bazooka ? 1 : 2) : (b == .bazooka ? 2 : 3)
                chargesMax = charges
            } else {
                boostDuree = b == .viseur ? 8 : 10
                boostJusqua = (boost == b ? max(temps, boostJusqua) : temps) + boostDuree
                boostDuree = boostJusqua - temps
            }
            boost = b
            let nom = [Boost.geant: "Curseur géant !", .viseur: "Viseur : ils te reviennent seuls !",
                       .roue: "Roue multicolore : il va ramer !", .bazooka: "Curseur bazooka !"][b] ?? ""
            dire(nom, or, pendant: 1.5)
        }
    }

    /// Un membre de rechange : la même place vide en pointillés que sur le héros quand il vient de perdre un membre
    /// (Erwan : « qu'on comprenne bien »), avec un « + », et le même battement. Un contour sombre sous les pointillés
    /// blancs, pour un bureau clair comme sombre.
    private func membreBonus() -> SKSpriteNode {
        let t = 44 * ks
        let n = SKSpriteNode(color: .clear, size: CGSize(width: t, height: t))
        let forme = CGPath(roundedRect: CGRect(x: -t / 2, y: -t / 2, width: t, height: t), cornerWidth: t * 0.24, cornerHeight: t * 0.24,
                           transform: nil)
        let pointilles = forme.copy(dashingWithPhase: 0, lengths: [t * 0.13, t * 0.09])
        let plus = CGMutablePath()
        plus.move(to: CGPoint(x: -t * 0.22, y: 0)); plus.addLine(to: CGPoint(x: t * 0.22, y: 0))
        plus.move(to: CGPoint(x: 0, y: -t * 0.22)); plus.addLine(to: CGPoint(x: 0, y: t * 0.22))
        let fond = SKShapeNode(path: forme)
        fond.fillColor = NSColor(white: 1, alpha: 0.16)
        fond.strokeColor = .clear
        n.addChild(fond)
        let pouls = SKNode()
        pouls.name = "pouls"
        for (couleur, largeur) in [(NSColor(white: 0, alpha: 0.5), t * 0.12), (NSColor.white, t * 0.06)] {
            let p = SKShapeNode(path: pointilles)
            p.strokeColor = couleur
            p.lineWidth = largeur
            p.lineCap = .round
            pouls.addChild(p)
            let c = SKShapeNode(path: plus)
            c.strokeColor = couleur
            c.lineWidth = largeur * 1.7
            c.lineCap = .round
            pouls.addChild(c)
        }
        n.addChild(pouls)
        return n
    }

    /// Un bonus pour tes curseurs : le curseur tel que le boost le rend (géant, dans un viseur, la roue, le bazooka en
    /// feu), ou un curseur de plus avec son « +1 ». Le nœud a la taille du dessin (pour les rebonds sur le Dock).
    private func curseurBonus(_ c: Contenu) -> SKSpriteNode {
        // l'ancienne taille des curseurs : un bonus est une enseigne, il doit se lire de loin
        let base = CGSize(width: 21 * ks, height: 34 * ks)
        func curseur(_ k: CGFloat) -> SKSpriteNode {
            SKSpriteNode(texture: texCurseur, size: CGSize(width: base.width * k, height: base.height * k))
        }
        func etiquette(_ t: String, _ taille: CGFloat, _ fond: NSColor, en p: CGPoint) -> SKNode {
            let l = SKLabelNode(text: t)
            l.fontName = NSFont.systemFont(ofSize: taille, weight: .black).fontName
            l.fontSize = taille
            l.fontColor = .white
            l.verticalAlignmentMode = .center
            l.horizontalAlignmentMode = .center
            let w = l.frame.width + taille * 0.7, h = taille * 1.35
            let pastille = SKShapeNode(rect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: h / 2)
            pastille.fillColor = fond
            pastille.strokeColor = .white
            pastille.lineWidth = 1.5 * ks
            pastille.position = p
            pastille.zPosition = 2
            pastille.addChild(l)
            return pastille
        }
        switch c {
        case .boost(.geant):
            // le curseur géant : celui qu'on obtient en secouant la souris
            let n = SKSpriteNode(color: .clear, size: CGSize(width: base.width * 2.1, height: base.height * 2.1))
            n.addChild(curseur(2.1))
            return n
        case .boost(.viseur):
            // un curseur dans une mire : il ira le chercher
            let r = 25 * ks
            let n = SKSpriteNode(color: .clear, size: CGSize(width: 2 * r, height: 2 * r))
            let mire = CGMutablePath()
            mire.addEllipse(in: CGRect(x: -r * 0.8, y: -r * 0.8, width: r * 1.6, height: r * 1.6))
            for (a, b) in [(CGPoint(x: -r, y: 0), CGPoint(x: -r * 0.55, y: 0)), (CGPoint(x: r * 0.55, y: 0), CGPoint(x: r, y: 0)),
                           (CGPoint(x: 0, y: -r), CGPoint(x: 0, y: -r * 0.55)), (CGPoint(x: 0, y: r * 0.55), CGPoint(x: 0, y: r))] {
                mire.move(to: a)
                mire.addLine(to: b)
            }
            for (couleur, largeur) in [(NSColor.black, 5 * ks), (NSColor.white, 2.4 * ks)] {
                let t = SKShapeNode(path: mire)
                t.strokeColor = couleur
                t.lineWidth = largeur
                t.lineCap = .round
                n.addChild(t)
            }
            let c = curseur(0.9)
            c.position = CGPoint(x: base.width * 0.2, y: -base.height * 0.15)
            c.zPosition = 1
            n.addChild(c)
            return n
        case .boost(.roue):
            // la roue multicolore, qui tourne
            let n = SKSpriteNode(color: .clear, size: CGSize(width: 44 * ks, height: 44 * ks))
            let roue = SKSpriteNode(texture: texRoue, size: n.size)
            roue.name = "roue"
            n.addChild(roue)
            return n
        case .boost(.bazooka):
            // le bonus ++ : le curseur orange, pointe en haut comme une roquette, sa traînée de feu
            let n = SKSpriteNode(color: .clear, size: CGSize(width: base.width * 1.6, height: base.height * 2.2))
            let c = curseur(1.6)
            c.color = orange
            c.colorBlendFactor = 0.6
            c.zRotation = .pi / 2 - SceneJeu.angleCurseur
            c.position = CGPoint(x: 0, y: base.height * 0.3)
            c.zPosition = 1
            n.addChild(c)
            for (i, (rayon, couleur)) in [(5.5, orange), (4.0, or), (2.8, orange)].enumerated() {
                let f = SKShapeNode(circleOfRadius: CGFloat(rayon) * ks)
                f.fillColor = couleur
                f.strokeColor = .clear
                f.position = CGPoint(x: 0, y: -base.height * 0.45 - CGFloat(i) * 9 * ks)
                n.addChild(f)
            }
            n.addChild(etiquette("++", 11 * ks, or, en: CGPoint(x: base.width * 0.95, y: base.height * 0.75)))
            return n
        default:
            // un curseur de plus
            let n = SKSpriteNode(color: .clear, size: CGSize(width: base.width * 1.4, height: base.height * 1.4))
            n.addChild(curseur(1.4))
            n.addChild(etiquette("+1", 12 * ks, NSColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1),
                                 en: CGPoint(x: base.width * 0.85, y: base.height * 0.55)))
            return n
        }
    }

    /// La roue multicolore l'a touché : il rame, figé dehors, sans rien lancer.
    private func geler() {
        gele = 3
        rayonX = nil
        rayonCharge = 0
        rayon.path = nil
        annonce.path = nil
        dire("Il rame…", or, pendant: 1.6)
    }

    // MARK: Les coups

    private func touche(depuis p: CGPoint) {
        guard intouchable <= 0, phase == .combat else { return }
        intouchable = 1.3
        coupsRecus += 1
        guard let (partie, n) = heros.perdre() else {
            perdre()
            return
        }
        // le membre perdu est projeté loin (de l'autre côté si le bord est trop près), retombe sur le Dock et t'y attend
        let monde = heros.racine.convert(n.position, to: self)
        n.removeFromParent()
        n.position = monde
        n.setScale(1)
        n.zPosition = 27
        addChild(n)
        var sens: CGFloat = monde.x < p.x ? -1 : 1
        if (sens < 0 && hx - dockMin < 400 * ks) || (sens > 0 && dockMax - hx < 400 * ks) { sens = -sens }
        let vol: CGFloat = 0.85
        let v = CGVector(dx: sens * CGFloat.random(in: 360...520) * ks / vol, dy: 0.5 * g * vol)
        tombes.append(Tombe(n, partie, v, CGFloat.random(in: -8...8)))
        heros.fantome(partie, true)
        if bullesMembre < 2 {
            bullesMembre += 1
            let nom = [Heros.Partie.torse: "ton torse", .brasG: "ton bras", .brasD: "ton bras", .jambeG: "ta jambe", .jambeD: "ta jambe"][partie] ?? "ton membre"
            dire("Reprends \(nom) !", or, pendant: 1.6)
        }
    }

    /// Les membres perdus : projetés loin, ils retombent sur le Dock et n'y restent qu'un instant (ils clignotent vite) ; passe
    /// dessus pour les remettre (Erwan : « trouver un moyen de récupérer des membres »). Il les vise, comme tes curseurs.
    /// Un curseur revient en main ; s'il appartenait à un « +1 » dont le temps est fini, il disparaît.
    private func rendre(_ p: CGPoint) {
        if aRendre > 0 { aRendre -= 1; eclat(p, or) } else { enMain += 1 }
    }

    /// Les curseurs en plus dont le temps est fini : un de moins en main, sinon un planté dans le Dock, sinon le prochain
    /// qui reviendra.
    private func extrasAvance() {
        while let fin = extras.first, temps >= fin {
            extras.removeFirst()
            possedes -= 1
            if enMain > 0 {
                enMain -= 1
                eclat(main(), or)
            } else if let i = lances.firstIndex(where: { $0.etat == .plante }) {
                eclat(lances[i].noeud.position, or)
                lances[i].noeud.removeFromParent()
                lances.remove(at: i)
            } else {
                aRendre += 1
            }
        }
    }

    /// Un membre perdu, dès qu'il est projeté : le halo bleu des bonus, l'anneau du temps qu'il reste, le fil jusqu'à sa
    /// place vide.
    private func signalerMembre(_ t: Tombe) {
        let p = t.noeud.position
        let r = max(t.noeud.size.width, t.noeud.size.height) * 0.62 + 6 * ks
        if t.halo.parent == nil {
            let tirets = CGPath(ellipseIn: CGRect(x: -r - 7 * ks, y: -r - 7 * ks, width: 2 * r + 14 * ks, height: 2 * r + 14 * ks), transform: nil)
                .copy(dashingWithPhase: 0, lengths: [7 * ks, 6 * ks])
            t.halo.path = tirets
            t.halo.strokeColor = bleu
            t.halo.lineWidth = 2 * ks
            t.halo.zPosition = 26
            t.anneau.strokeColor = bleu
            t.anneau.lineWidth = 3 * ks
            t.anneau.lineCap = .round
            t.anneau.zPosition = 26
            t.fil.lineWidth = 1.5 * ks
            t.fil.lineCap = .round
            t.fil.zPosition = 25
            for n in [t.fil, t.halo, t.anneau] { addChild(n) }
        }
        t.halo.position = p
        t.halo.zRotation -= 0.035
        // le temps qu'il reste : l'anneau se vide
        let reste = CGFloat(max(0, 1 - t.t / fenetreMembre))
        let arc = CGMutablePath()
        arc.addArc(center: .zero, radius: r, startAngle: .pi / 2, endAngle: .pi / 2 - reste * 2 * .pi, clockwise: true)
        t.anneau.path = arc
        t.anneau.position = p
        // le fil, de sa place vide sur le héros jusqu'à lui (blanc, bordé de sombre pour tous les bureaux) ; discret
        // (Erwan, 24/10 : « plus transparent, discret ») : fin, pâle, un pouls lent ; le halo et l'anneau font le signal
        if let place = heros.placeVide(t.partie, dans: self) {
            let l = CGMutablePath()
            l.move(to: place)
            l.addQuadCurve(to: p, control: CGPoint(x: (place.x + p.x) / 2, y: max(place.y, p.y) + 40 * ks))
            let tirets = l.copy(dashingWithPhase: CGFloat(-temps * 30), lengths: [5 * ks, 7 * ks])
            t.fil.path = tirets
            t.fil.strokeColor = NSColor(white: 1, alpha: 0.7)
            t.fil.glowWidth = 0
            if t.fil.children.isEmpty {
                let ombre = SKShapeNode()
                ombre.lineWidth = 3 * ks
                ombre.lineCap = .round
                ombre.strokeColor = NSColor(white: 0, alpha: 0.18)
                ombre.zPosition = -0.1
                t.fil.addChild(ombre)
            }
            (t.fil.children.first as? SKShapeNode)?.path = tirets
            t.fil.alpha = 0.3 + 0.15 * abs(sin(CGFloat(t.t) * 2.5))
        } else {
            t.fil.path = nil
        }
        for n in [t.halo, t.anneau, t.fil] { n.isHidden = phase != .combat }
    }

    private func membresTombent(_ dt: Double) {
        tombes.removeAll { t in
            t.t += dt
            if !t.pose {
                t.v.dy -= g * CGFloat(dt)
                t.noeud.position.x = max(dockMin + 20 * ks, min(dockMax - 20 * ks, t.noeud.position.x + t.v.dx * CGFloat(dt)))
                t.noeud.position.y += t.v.dy * CGFloat(dt)
                t.noeud.zRotation += t.spin * CGFloat(dt)
                let bas = sol + t.noeud.size.height * 0.45
                if t.noeud.position.y < bas, t.v.dy < 0 {
                    t.noeud.position.y = bas
                    t.v.dy = -t.v.dy * 0.4
                    t.v.dx *= 0.6
                    t.spin *= 0.5
                    if t.v.dy < 120 * ks { t.pose = true }
                }
            } else {
                // posé, il se redresse et rebondit, comme une app du Dock qui réclame ton attention : « reprends-moi »
                let r = t.noeud.zRotation.truncatingRemainder(dividingBy: 2 * .pi)
                t.noeud.zRotation = r - (r > .pi ? r - 2 * .pi : (r < -.pi ? r + 2 * .pi : r)) * CGFloat(min(1, dt * 12))
                t.noeud.position.y = sol + t.noeud.size.height * 0.45 + abs(sin(CGFloat(t.t) * 7)) * 22 * ks
                if t.t > fenetreMembre - 0.7 { t.noeud.alpha = Int(t.t * 10) % 2 == 0 ? 0.35 : 1 }
            }
            // dès qu'il est projeté : le halo, l'anneau du temps, le fil jusqu'à sa place
            signalerMembre(t)
            if phase == .combat, t.t > 0.6, abs(hx - t.noeud.position.x) < 48 * ks, hy < sol + 100 * ks, heros.remettre(t.partie) {
                t.retirer()
                dire("Rattrapé !", or)
                rattrapes += 1
                return true
            }
            if t.t > fenetreMembre { t.retirer(); heros.fantome(t.partie, false); return true }
            return false
        }
    }

    // MARK: Fins

    private func gagner() {
        changer(.gagne)
        fin = temps
        rayonX = nil
        rayonCharge = 0
        rayon.path = nil
        annonce.path = nil
        bonus?.noeud.removeFromParent()
        bonus = nil
        for p in projectiles { p.noeud.removeFromParent(); p.ombre?.removeFromParent() }
        projectiles = []
        gele = 0
    }

    /// Gagné (Erwan : « le monstre tombe du notch ») : il tremble, les yeux en croix ; il se détache de l'encoche (qui
    /// redevient nette), tombe sur le Dock en tournant, rebondit en s'aplatissant, recrache tes apps ; puis il reste
    /// étendu sur le Dock, affaissé, les yeux en croix (Erwan : « il devrait rester dead sur le Dock »).
    private func chuteAvance(_ dt: Double) {
        guard let c = chute else {
            // l'agonie : des convulsions qui ralentissent, puis il s'étire comme une goutte qui va tomber
            guard phaseDepuis >= 0.85 else { agonie = phaseDepuis; sortie = 1; return }
            // il se détache : un corps libre, à sa place, à la forme exacte (étiré), qui reprendra sa forme en tombant
            let (_, bas, _, demi) = geometrie()
            let n = bureau.encoche
            let hb = max(30 * ks, n.minY - bas)
            let w = max(n.width * 0.34, 34) * k, h = 64 * k
            let forme = CGMutablePath()
            forme.move(to: CGPoint(x: -w, y: h * 0.15))
            forme.addCurve(to: CGPoint(x: 0, y: h * 0.5), control1: CGPoint(x: -w, y: h * 0.45), control2: CGPoint(x: -w * 0.5, y: h * 0.5))
            forme.addCurve(to: CGPoint(x: w, y: h * 0.15), control1: CGPoint(x: w * 0.5, y: h * 0.5), control2: CGPoint(x: w, y: h * 0.45))
            forme.addCurve(to: CGPoint(x: 0, y: -h * 0.5), control1: CGPoint(x: w, y: -h * 0.36), control2: CGPoint(x: w * 0.55, y: -h * 0.5))
            forme.addCurve(to: CGPoint(x: -w, y: h * 0.15), control1: CGPoint(x: -w * 0.55, y: -h * 0.5), control2: CGPoint(x: -w, y: -h * 0.36))
            let corpsLibre = SKShapeNode(path: forme)
            corpsLibre.fillColor = .black
            corpsLibre.strokeColor = .clear
            corpsLibre.zPosition = 10
            for sgn: CGFloat in [-1, 1] {
                let r = 7.5 * ks
                let oeil = SKShapeNode(circleOfRadius: r)
                oeil.fillColor = .white
                oeil.strokeColor = .clear
                oeil.position = CGPoint(x: sgn * demi * 0.4, y: h * 0.1)
                oeil.addChild(SceneJeu.croix(r * 0.55, 2.4 * ks))
                oeil.name = "oeil"
                corpsLibre.addChild(oeil)
            }
            // la bouche, restée entrouverte
            let bouche = SKShapeNode(ellipseOf: CGSize(width: w * 0.42, height: h * 0.16))
            bouche.fillColor = rouge
            bouche.strokeColor = .clear
            bouche.position = CGPoint(x: 0, y: -h * 0.16)
            bouche.name = "bouche"
            corpsLibre.addChild(bouche)
            corpsLibre.xScale = demi / w
            corpsLibre.yScale = hb / h
            corpsLibre.position = CGPoint(x: n.midX + penche, y: bas + hb * 0.5)
            corpsLibre.userData = ["demi": h * 0.5, "w": w]
            addChild(corpsLibre)
            chute = corpsLibre
            chuteV = -80 * ks
            mouX = 0; mouY = 0
            sortie = 0; vue = 0; vueV = 0; agonie = 0
            guet = 0
            return
        }
        let t = CGFloat(min(dt, 1 / 30))
        if let f = chuteFin, var fl = flaque {
            // KO sur le Dock : une flaque de gélatine qui ondule, se tasse d'un côté et fond ; deux derniers soubresauts
            // (il se contracte d'un coup, donc remonte)
            let ko = temps - f
            if soubresauts == 0, ko > 1.4 { soubresauts = 1; fl.lV -= 1.5 * fl.l0; fl.rideV += 3 }
            if soubresauts == 1, ko > 2.6 { soubresauts = 2; fl.lV -= 0.8 * fl.l0; fl.rideV -= 2 }
            // il fond : il s'étale doucement, 5 s durant
            let fonte = CGFloat(min(1, ko / 5))
            let cible = fl.l0 * (1 + 0.2 * fonte * (2 - fonte))
            // des ressorts mous : il dépasse, revient, ondule plusieurs fois avant de se poser
            fl.lV += (55 * (cible - fl.l) - 4 * fl.lV) * t
            fl.l += fl.lV * t
            fl.sommetV += (35 * (fl.cote * 0.3 - fl.sommet) - 3.5 * fl.sommetV) * t
            fl.sommet += fl.sommetV * t
            fl.rideV += (90 * -fl.ride - 3 * fl.rideV) * t
            fl.ride += fl.rideV * t
            flaque = fl
            dessinerFlaque(c, fl, fonte)
            return
        }
        let demiH = (c.userData?["demi"] as? CGFloat) ?? 30 * ks
        chuteV -= g * CGFloat(dt)
        c.position.y += chuteV * CGFloat(dt)
        c.zRotation += CGFloat(dt) * (chuteRebonds == 0 ? 0.6 : -0.35)
        // de la gélatine : il reprend sa forme en ondulant
        mouX += (150 * (1 - c.xScale) - 7 * mouX) * t
        mouY += (150 * (1 - c.yScale) - 7 * mouY) * t
        c.xScale += mouX * t
        c.yScale += mouY * t
        guard c.position.y - demiH <= sol, chuteV < 0 else { return }
        c.position.y = sol + demiH
        chuteRebonds += 1
        if chuteRebonds == 1 {
            // le choc : il s'aplatit et rebondit
            chuteV = -chuteV * 0.38
            c.xScale = 1.42
            c.yScale = 0.6
            mouX = 0; mouY = 0
            eclat(CGPoint(x: c.position.x, y: sol), .white, rayon: 26 * ks, epaisseur: 3 * ks)
        } else {
            // il retombe pour de bon et recrache tes apps ; il restera là
            chuteFin = temps
            chuteV = 0
            eclat(c.position, .white, rayon: 40 * ks, epaisseur: 3 * ks)
            for _ in 0..<12 {
                lancer(.pluie, depuis: c.position, v: CGVector(dx: CGFloat.random(in: -520...520) * ks, dy: CGFloat.random(in: 420...900) * ks),
                       taille: 40 * ks).t = 1
            }
            // il devient une flaque : posée à plat, sa base sur le Dock ; le choc l'étale d'un coup, il se tassera du
            // côté où il penchait
            let rot = atan2(sin(c.zRotation), cos(c.zRotation))
            let w = (c.userData?["w"] as? CGFloat) ?? 60 * ks
            let l0 = w * 1.15
            flaque = Flaque(l: l0 * 1.1, lV: 3 * l0, sommet: max(-0.5, min(0.5, -rot * 1.5)), rideV: 4,
                            aire: l0 * demiH * 2 * 0.72, l0: l0, cote: rot >= 0 ? -1 : 1)
            c.zRotation = 0
            c.xScale = 1
            c.yScale = 1
            c.position.y = sol - 1.5 * ks
            if let fl = flaque { dessinerFlaque(c, fl, 0) }
        }
    }

    /// La flaque : sa base colle au Dock ; un dos bombé aux bords ronds, dont le sommet glisse du côté où il se tasse ;
    /// un pied qui s'étale quand il fond ; les yeux en croix et la bouche suivent son dos ; un reflet, comme sur une
    /// gelée.
    private func dessinerFlaque(_ c: SKShapeNode, _ fl: Flaque, _ fonte: CGFloat) {
        let l = max(fl.l, fl.l0 * 0.55)
        let h = fl.aire / l
        let pied = 0.14 * fonte
        let u0 = max(-0.55, min(0.55, fl.sommet))
        // sa hauteur en u (de -1 à 1) : un dôme aux bords ronds, son sommet en u0, l'onde qui le parcourt
        func dos(_ u: CGFloat) -> CGFloat {
            let s = u < u0 ? (u - u0) / (1 + u0) : (u - u0) / (1 - u0)
            return h * pow(max(0, 1 - s * s), 0.5) * (1 + fl.ride * 0.16 * sin(.pi * (u + 1) * 1.5))
        }
        let bord: CGFloat = 0.96
        let chemin = CGMutablePath()
        chemin.move(to: CGPoint(x: -l * (1 + pied), y: 0))
        chemin.addQuadCurve(to: CGPoint(x: -bord * l, y: dos(-bord)), control: CGPoint(x: -l * 1.03, y: 0))
        for i in 1...40 {
            let u = -bord + 2 * bord * CGFloat(i) / 40
            chemin.addLine(to: CGPoint(x: u * l, y: dos(u)))
        }
        chemin.addQuadCurve(to: CGPoint(x: l * (1 + pied), y: 0), control: CGPoint(x: l * 1.03, y: 0))
        chemin.closeSubpath()
        c.path = chemin
        // les yeux, de part et d'autre du sommet, à mi-hauteur, penchés comme son dos ; ils s'affaissent un peu
        func pente(_ u: CGFloat) -> CGFloat { atan2(dos(u + 0.05) - dos(u - 0.05), 0.1 * l) }
        for (i, oeil) in c.children.filter({ $0.name == "oeil" }).enumerated() {
            let u = u0 * 0.6 + (i == 0 ? -0.34 : 0.34)
            oeil.position = CGPoint(x: u * l, y: dos(u) * 0.58)
            oeil.zRotation = pente(u) * 0.7
            oeil.xScale = 1.3
            oeil.yScale = 1.15
        }
        if let bouche = c.childNode(withName: "bouche") {
            let u = u0 * 0.6 + 0.04
            bouche.position = CGPoint(x: u * l, y: dos(u) * 0.27)
            bouche.zRotation = pente(u) * 0.7
            bouche.xScale = 0.8
            bouche.yScale = 0.75
        }
        // le reflet : un trait clair le long de son dos, du côté de la lumière
        let reflet = (c.childNode(withName: "reflet") as? SKShapeNode) ?? {
            let r = SKShapeNode()
            r.name = "reflet"
            r.strokeColor = NSColor(white: 1, alpha: 0.2)
            r.lineWidth = 3.5 * ks
            r.lineCap = .round
            r.zPosition = 0.5
            c.addChild(r)
            return r
        }()
        let trait = CGMutablePath()
        for i in 0...12 {
            let u = u0 - 0.62 + 0.4 * CGFloat(i) / 12
            let p = CGPoint(x: u * l * 0.9, y: dos(u) * 0.84)
            if i == 0 { trait.move(to: p) } else { trait.addLine(to: p) }
        }
        reflet.path = trait
    }

    /// Perdu : il te met à la corbeille (Erwan : la fin, ce n'est pas « avalé »). La tête Finder file, en cloche, dans la
    /// Corbeille du Dock (sa dernière place).
    private func perdre() {
        changer(.perdu)
        fin = temps
        bonus?.noeud.removeFromParent()
        bonus = nil
        rayonX = nil
        rayonCharge = 0
        rayon.path = nil
        annonce.path = nil
        if let tete = heros.morceaux[.tete] {
            let monde = heros.racine.convert(tete.position, to: self)
            tete.removeFromParent()
            tete.position = monde
            tete.zPosition = 32
            addChild(tete)
            versCorbeille = (tete, monde)
        }
        corbeille.texture = texCorbeille
        corbeille.size = CGSize(width: pasDock / 1.12, height: pasDock / 1.12)
        corbeille.zPosition = 31
        corbeille.alpha = 1
        if corbeille.parent == nil { addChild(corbeille) }
    }

    /// À la corbeille (Erwan : « il devrait y avoir une animation ») : la Corbeille du Dock se soulève de sa place, la
    /// tête Finder vole en tournoyant et plonge dedans ; la Corbeille tremble et se remplit, des boules de papier
    /// volent, le son du Mac « mettre à la corbeille » ; puis elle redescend dans le Dock.
    private func corbeilleAvance(_ dt: Double) {
        let T = phaseDepuis
        let taille = pasDock / 1.12
        let place = CGPoint(x: dockMax - pasDock * 0.5, y: max(taille * 0.5, sol * 0.5))
        let u = CGFloat(min(1, T / 0.35))
        let monte = 1 + 2.2 * pow(u - 1, 3) + 1.2 * pow(u - 1, 2)
        var echelle = 1 + 0.5 * monte
        var y = place.y + 40 * ks * monte
        if T > 1.9 {
            let w = CGFloat(min(1, (T - 1.9) / 0.4))
            echelle = 1.5 - 0.5 * w
            y = place.y + 40 * ks * (1 - w)
            corbeille.alpha = 1 - w
        }
        corbeille.position = CGPoint(x: place.x, y: y)
        corbeille.setScale(echelle)
        corbeille.zRotation = T > 1.25 ? sin(CGFloat(T) * 40) * 0.18 * CGFloat(max(0, 1 - (T - 1.25) / 0.45)) : 0
        guard let (tete, a) = versCorbeille else { return }
        let v = CGFloat(max(0, min(1, (T - 0.2) / 1.05)))
        let b = CGPoint(x: place.x, y: y + taille * echelle * 0.25)
        tete.position = CGPoint(x: a.x + (b.x - a.x) * v, y: a.y + (b.y - a.y) * v + sin(v * .pi) * 300 * ks)
        tete.zRotation = -v * 7
        tete.setScale(1 - 0.7 * v)
        guard v >= 1 else { return }
        tete.isHidden = true
        versCorbeille = nil
        corbeille.texture = texCorbeillePleine
        eclat(b, .white, rayon: 20 * ks, epaisseur: 3 * ks)
        for _ in 0..<8 {
            let n = SKShapeNode(circleOfRadius: CGFloat.random(in: 4...7) * ks)
            n.fillColor = NSColor(white: 0.97, alpha: 1)
            n.strokeColor = NSColor(white: 0.65, alpha: 1)
            n.lineWidth = 1
            n.position = b
            n.zPosition = 33
            addChild(n)
            papiers.append((n, CGVector(dx: CGFloat.random(in: -260...260) * ks, dy: CGFloat.random(in: 320...640) * ks), 0))
        }
        if !robot {
            NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/finder/move to trash.aif",
                    byReference: true)?.play()
        }
    }

    /// Pour la capture : où en est la partie.
    var resume: String {
        let partis = lances.map { "\($0.etat)" }
        return "phase \(phase) · \(Int(temps)) s · colère \(colere) · monstre \(Int(max(0, pv))) PV (\(etat)\(gele > 0 ? ", il rame" : "")) · "
            + "héros \(heros.restants.count) membres, \(coupsRecus) coups reçus, \(rattrapes) rattrapés\(tombes.isEmpty ? "" : " (\(tombes.count) au sol)")"
            + " · curseurs \(enMain)/\(possedes) en main \(partis)" + (boost == .aucun ? "" : " · boost \(boost)") + (rouesLancees > 0 ? " · roues \(rouesQuiTouchent)/\(rouesLancees)" : "") + (projectiles.contains { $0.genre == .pluie && $0.casse == nil } ? " · pluie" : "") + (projectiles.isEmpty ? "" : " · \(projectiles.count) apps en l'air") + (bonus.map { " · bonus \($0.contenu) en x \(Int($0.x))" } ?? "") + (rayonCharge > 0 ? " · le laser charge" : (rayonX != nil ? " · le laser balaie" : ""))
    }

    // MARK: Dessin

    /// Sa forme : l'encoche, et sous elle sa tête noire qui pend (toujours la même taille). Caché, il ne laisse dépasser
    /// qu'un liseré sous l'encoche, juste assez pour ses yeux : l'encoche d'un MacBook n'a pas de pixels (Erwan).
    private func geometrie() -> (CGPath, CGFloat, CGPoint, CGFloat) {
        let n = bureau.encoche
        let haut = size.height + 3
        let sv = max(0, vue)
        let cx = n.midX
        let w = n.width * apparition
        let x0 = cx - w / 2, x1 = cx + w / 2
        let yN = n.minY
        let r = min(10, n.height * 0.35) * apparition
        // il respire : deux souffles mêlés, en gardant son volume (plus long, plus mince)
        let souffle = (sin(CGFloat(temps) * 2.3) + 0.35 * sin(CGFloat(temps) * 3.7 + 1)) * min(1, sv)
        // sa vitesse l'étire ou l'écrase ; l'élan, les coups et l'agonie le déforment
        let etire = max(-1, min(1, vueV * 0.06))
        var fh = 1 + 0.16 * etire + 0.12 * elan - 0.2 * choc
        var fw = 1 - 0.08 * etire - 0.05 * elan + 0.1 * choc
        if agonie > 0 {
            let a = CGFloat(agonie)
            let spasme = sin(pow(a, 0.75) * 34) * max(0, 1 - a / 0.85) * 0.14
            let x = max(0, min(1, (a - 0.45) / 0.4))
            let goutte = x * x * (3 - 2 * x)
            fh *= 1 + spasme + 0.55 * goutte
            fw *= 1 - spasme * 0.6 - 0.12 * goutte
        }
        let liseré = 22 * ks * guet
        let hb = max(liseré, (64 * k * sv + 3.5 * ks * souffle) * fh)
        let ouvre = min(1, sv * 1.4)
        let demi = (max(n.width * 0.34, 34) * k * ouvre - 1.5 * ks * souffle) * fw + n.width * 0.32 * (1 - ouvre) * guet
        // le bas de la tête se penche, l'attache à l'encoche ne bouge pas
        let pb = penche * min(1, sv)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: haut))
        p.addLine(to: CGPoint(x: x0, y: yN + r))
        if hb < 2 || demi < 2 {
            p.addQuadCurve(to: CGPoint(x: x0 + r, y: yN), control: CGPoint(x: x0, y: yN))
            p.addLine(to: CGPoint(x: x1 - r, y: yN))
            p.addQuadCurve(to: CGPoint(x: x1, y: yN + r), control: CGPoint(x: x1, y: yN))
        } else {
            p.addCurve(to: CGPoint(x: cx - demi + pb * 0.6, y: yN - hb * 0.5),
                       control1: CGPoint(x: x0, y: yN - hb * 0.1), control2: CGPoint(x: cx - demi + pb * 0.3, y: yN - hb * 0.16))
            p.addCurve(to: CGPoint(x: cx + pb, y: yN - hb),
                       control1: CGPoint(x: cx - demi + pb * 0.8, y: yN - hb * 0.86), control2: CGPoint(x: cx - demi * 0.55 + pb, y: yN - hb))
            p.addCurve(to: CGPoint(x: cx + demi + pb * 0.6, y: yN - hb * 0.5),
                       control1: CGPoint(x: cx + demi * 0.55 + pb, y: yN - hb), control2: CGPoint(x: cx + demi + pb * 0.8, y: yN - hb * 0.86))
            p.addCurve(to: CGPoint(x: x1, y: yN + r),
                       control1: CGPoint(x: cx + demi + pb * 0.3, y: yN - hb * 0.16), control2: CGPoint(x: x1, y: yN - hb * 0.1))
        }
        p.addLine(to: CGPoint(x: x1, y: haut))
        p.closeSubpath()
        return (p, yN - hb, CGPoint(x: cx + pb, y: yN - hb * 0.72), max(demi, n.width * 0.4))
    }

    /// Les ressorts de sa chair, à chaque image.
    private func chair(_ dt: Double) {
        let t = CGFloat(min(dt, 1 / 30))
        func ressort(_ x: inout CGFloat, _ v: inout CGFloat, vers cible: CGFloat, _ raideur: CGFloat, _ amorti: CGFloat) {
            v += (raideur * (cible - x) - amorti * v) * t
            x += v * t
        }
        // sortir : il dépasse un peu sa course et se rattrape ; rentrer : il se laisse aspirer
        ressort(&vue, &vueV, vers: sortie, 170, 15)
        let n = bureau.encoche
        let versToi = max(-1, min(1, (hx - n.midX) / (300 * ks)))
        ressort(&penche, &pencheV, vers: versToi * 14 * ks, 40, 7)
        ressort(&choc, &chocV, vers: 0, 260, 12)
        let ramasse: CGFloat = phase == .combat && etat == .dehors && avantAttaque < 0.35 && gele <= 0 && rayonCharge <= 0 ? -1 : 0
        ressort(&elan, &elanV, vers: ramasse, 120, 11)
        // un coup (blesse qui monte) : il se recroqueville, pâlit, part de côté ; une colère : il rugit
        if blesse > dernierBlesse + 0.01 {
            chocV += 5 + CGFloat(blesse) * 18
            flash = 1
            pencheV += CGFloat.random(in: -1...1) * 220 * ks
        }
        dernierBlesse = blesse
        flash = max(0, flash - t * 5)
        // les paupières
        clinDepuis += Double(t)
        prochainClin -= Double(t)
        if prochainClin <= 0 { clinDepuis = 0; prochainClin = Double.random(in: 0...1) < 0.25 ? 0.3 : Double.random(in: 2...5) }
        clin = clinDepuis < 0.15 ? sin(CGFloat(clinDepuis / 0.15) * .pi) : 0
        // le regard : vers toi ; caché ou entre deux attaques, un coup d'œil ailleurs de temps en temps
        prochainCoupDOeil -= Double(t)
        let toi = CGVector(dx: hx - n.midX, dy: hy - (n.minY - 30 * ks))
        let lt = max(1, hypot(toi.dx, toi.dy))
        if prochainCoupDOeil <= 0 {
            let ailleurs = Double.random(in: 0...1) < (vue < 0.3 ? 0.5 : 0.2)
            let a = CGFloat.random(in: -2.6 ... -0.5)
            visee = ailleurs ? CGVector(dx: cos(a), dy: sin(a)) : CGVector(dx: toi.dx / lt, dy: toi.dy / lt)
            prochainCoupDOeil = ailleurs ? Double.random(in: 0.5...0.9) : Double.random(in: 1.2...2.6)
        }
        // entre deux coups d'œil, il te suit
        if prochainCoupDOeil > 0, hypot(visee.dx - toi.dx / lt, visee.dy - toi.dy / lt) < 0.6 { visee = CGVector(dx: toi.dx / lt, dy: toi.dy / lt) }
        regard.dx += (visee.dx - regard.dx) * min(1, t * 9)
        regard.dy += (visee.dy - regard.dy) * min(1, t * 9)
    }

    private func dessinerMonstre() {
        let (path, bas, g0, demi) = geometrie()
        corps.path = apparition > 0.01 ? path : nil
        corps.fillColor = NSColor(white: 0.3 * flash, alpha: 1)
        let n = bureau.encoche
        let hb = n.minY - bas
        // ses yeux : dehors, dans sa tête ; caché, dans le liseré sous l'encoche (jamais dans l'encoche elle-même)
        let dehors = vue > 0.3
        let pb = penche * min(1, max(0, vue))
        let rayonOeil = (dehors ? 7.5 : 5) * ks
        let yOeil = dehors ? n.minY - hb * 0.4 : n.minY - hb * 0.5
        let ecart = dehors ? demi * 0.4 : n.width * 0.2
        let charge = rayonCharge > 0 || rayonX != nil
        let visibles = (phase == .eveil || phase == .combat || phase == .perdu || (phase == .gagne && chute == nil)) && hb > 2 * rayonOeil
        var plisse: CGFloat = phase == .perdu ? 0.35 : 1
        if phase != .gagne {
            plisse *= max(0.08, 1 - clin)
            if choc > 0.15 { plisse *= max(0.45, 1 - choc) }   // touché : il plisse les yeux
            if elan < -0.3 { plisse *= 0.78 }                  // il se ramasse : l'œil mauvais
        }
        for (s, (o, p)) in zip([-1.0, 1.0], zip(yeux, pupilles)) {
            let c = CGPoint(x: n.midX + CGFloat(s) * ecart + pb * 0.75, y: yOeil)
            o.path = CGPath(ellipseIn: CGRect(x: -rayonOeil, y: -rayonOeil * plisse, width: 2 * rayonOeil, height: 2 * rayonOeil * plisse), transform: nil)
            o.position = c
            o.fillColor = charge ? rouge : .white
            o.isHidden = !visibles
            if phase == .gagne {
                // vaincu : les yeux en croix
                p.path = SceneJeu.croixChemin(rayonOeil * 0.55)
                p.fillColor = .clear
                p.strokeColor = .black
                p.lineWidth = 2.4 * ks
                p.position = c
            } else {
                p.path = CGPath(ellipseIn: CGRect(x: -rayonOeil * 0.45, y: -rayonOeil * 0.45, width: rayonOeil * 0.9, height: rayonOeil * 0.9), transform: nil)
                p.position = CGPoint(x: c.x + regard.dx * rayonOeil * 0.45, y: c.y + regard.dy * rayonOeil * 0.45 * plisse)
            }
            p.isHidden = o.isHidden || phase == .perdu
        }
        // il rame : la roue multicolore tourne à côté de sa tête
        roueTete.isHidden = gele <= 0
        roueTete.position = CGPoint(x: n.midX + pb + demi + 22 * ks, y: n.minY - hb * 0.45)
        roueTete.zRotation = CGFloat(-temps * 9)
        let o = max(ouverture, phase == .perdu ? 1 : 0, min(1, choc * 0.9), agonie > 0 ? 0.85 : 0)
        let lw = (14 + 26 * o) * ks, lh = (3 + 18 * o) * ks
        gueule.path = CGPath(ellipseIn: CGRect(x: g0.x - lw / 2, y: g0.y - lh / 2, width: lw, height: lh), transform: nil)
        gueule.isHidden = vue < 0.4
        let w: CGFloat = 150 * ks
        let r = CGRect(x: n.midX - w / 2, y: bas - 22 * ks, width: w, height: 6 * ks)
        barreFond.path = CGPath(roundedRect: r, cornerWidth: 3 * ks, cornerHeight: 3 * ks, transform: nil)
        barrePV.path = CGPath(roundedRect: CGRect(x: r.minX, y: r.minY, width: w * CGFloat(max(0, pv) / pvMax), height: r.height),
                              cornerWidth: 3 * ks, cornerHeight: 3 * ks, transform: nil)
        barreFond.isHidden = phase != .combat || sortie < 0.5
        barrePV.isHidden = barreFond.isHidden
    }

    // MARK: Les dessins des curseurs

    static func croixChemin(_ r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -r, y: -r)); p.addLine(to: CGPoint(x: r, y: r))
        p.move(to: CGPoint(x: -r, y: r)); p.addLine(to: CGPoint(x: r, y: -r))
        return p
    }

    /// Une croix noire (les yeux du monstre vaincu).
    static func croix(_ r: CGFloat, _ epaisseur: CGFloat) -> SKShapeNode {
        let n = SKShapeNode(path: croixChemin(r))
        n.strokeColor = .black
        n.lineWidth = epaisseur
        n.lineCap = .round
        return n
    }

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

    private func eclat(_ p: CGPoint, _ couleur: NSColor, rayon: CGFloat = 5, epaisseur: CGFloat = 2) {
        let n = SKShapeNode(circleOfRadius: rayon)
        n.strokeColor = couleur
        n.lineWidth = epaisseur
        n.fillColor = .clear
        n.position = p
        n.zPosition = 29
        addChild(n)
        eclats.append((n, 0))
    }
}
