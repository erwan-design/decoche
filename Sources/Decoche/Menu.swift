import AppKit

/// Le mini menu du jeu (Erwan : « quand je clique sur l'icône, un mini menu avec un bouton Jouer, et pareil quand la
/// partie est perdue ») : un panneau de verre au milieu de l'écran, comme un panneau du Mac, avec l'icône du jeu.
/// Trois moments : l'accueil (Jouer), la pause d'échap (Reprendre, Recommencer), la fin (Rejouer) ; Fermer partout
/// (Erwan : « quitter ne devrait pas enlever l'app du Dock, juste fermer » : le jeu s'efface, Décoche reste dans le Dock).
/// ↑ ↓ (ou Z S) pour choisir, espace ou entrée pour valider ; la souris marche aussi (survol et clic).
/// Le dessin est celui d'Erwan (Figma, 24/10, cadre 34:83, à ×2) : le titre et la phrase à gauche, l'icône à droite ;
/// la difficulté dans un rail arrondi ; des boutons en gélule pleine largeur, titre et raccourci centrés ; en bas, un
/// filet et « Touches à connaître » au-dessus des commandes.
final class MenuPause: NSVisualEffectView {
    enum Choix {
        case jouer, reprendre, rejouer, recommencer, fermer
        var titre: String {
            switch self {
            case .jouer: "Jouer"
            case .reprendre: "Reprendre"
            case .rejouer: "Rejouer"
            case .recommencer: "Recommencer"
            case .fermer: "Fermer"
            }
        }
        var raccourci: String {
            switch self {
            case .jouer, .rejouer: "espace"
            case .reprendre: "échap"
            case .recommencer: ""
            case .fermer: "⌘W"
            }
        }
    }

    var valider: ((Choix) -> Void)?
    /// La difficulté choisie (le contrôle segmenté, à l'accueil et à la fin).
    var changerDifficulte: ((Difficulte) -> Void)?
    private(set) var choisi = Choix.jouer
    private var choix: [Choix] = []
    private var lignes: [Ligne] = []
    private let voile = NSView()
    private let icone = NSImageView()
    private let titre = NSTextField(labelWithString: "DÉCOCHE")
    private let sousTitre = NSTextField(labelWithString: "")
    private let difficulte = Segments(Difficulte.allCases.map(\.titre))
    private let filet = NSView()
    private let aTitre = NSTextField(labelWithString: "TOUCHES À CONNAÎTRE")
    private let aide = NSTextField(labelWithString: Clavier.aide)
    /// Les mesures du dessin d'Erwan, divisées par deux.
    private let largeur: CGFloat = 396, marge: CGFloat = 28, ecart: CGFloat = 16

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 396, height: 360))
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        appearance = NSAppearance(named: .vibrantDark)
        maskImage = MenuPause.arrondi(22)
        // les coins : le masque n'arrondit que le flou du verre ; le fond sombre et les lignes sont des calques, qui
        // débordaient en carré (Erwan, 24/10 : « bug arrondi fenêtre ») : tout le panneau est découpé à son arrondi
        wantsLayer = true
        layer?.cornerRadius = 22
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        // le fond sombre du dessin (#1A1A21 à 80 %), par-dessus le flou du verre
        voile.wantsLayer = true
        voile.layer?.backgroundColor = NSColor(srgbRed: 26 / 255, green: 26 / 255, blue: 33 / 255, alpha: 0.6).cgColor
        voile.layer?.cornerRadius = 22
        voile.layer?.cornerCurve = .continuous
        voile.autoresizingMask = [.width, .height]
        addSubview(voile)
        icone.image = NSApp.applicationIconImage
        icone.imageScaling = .scaleProportionallyUpOrDown
        titre.font = .systemFont(ofSize: 24, weight: .black)
        titre.textColor = .white
        sousTitre.font = .systemFont(ofSize: 13, weight: .medium)
        sousTitre.textColor = NSColor(white: 1, alpha: 0.55)
        sousTitre.lineBreakMode = .byTruncatingTail
        filet.wantsLayer = true
        filet.layer?.backgroundColor = NSColor(white: 1, alpha: 0.35).cgColor
        for (t, align) in [(aTitre, NSTextAlignment.center), (aide, .center)] {
            t.font = .systemFont(ofSize: 11, weight: .medium)
            t.textColor = NSColor(white: 1, alpha: 0.35)
            t.alignment = align
        }
        difficulte.choix = { [weak self] i in
            if let d = Difficulte(rawValue: i) { self?.changerDifficulte?(d) }
        }
        for v in [icone, titre, sousTitre, difficulte, filet, aTitre, aide] { addSubview(v) }
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Change la phrase sous le titre (l'objectif de la difficulté choisie, à l'accueil).
    func phrase(_ texte: String) { sousTitre.stringValue = texte }

    /// Ouvre le menu sur ces choix (le premier est choisi), avec ce sous-titre ; le panneau prend la hauteur qu'il faut
    /// et reste centré sur `centre`. Avec `difficulte`, le contrôle segmenté de la difficulté (avant une partie).
    func montrer(_ texte: String, _ choix: [Choix], centre: NSPoint, difficulte d: Difficulte? = nil) {
        self.choix = choix
        sousTitre.stringValue = texte
        for l in lignes { l.removeFromSuperview() }
        lignes = []
        difficulte.isHidden = d == nil
        if let d { difficulte.choisi = d.rawValue }
        let interieur = largeur - 2 * marge
        let entete: CGFloat = 68.5, segment: CGFloat = 40.5, ligne: CGFloat = 40, pied: CGFloat = 51.5
        let lignesH = CGFloat(choix.count) * ligne + CGFloat(choix.count - 1) * 6
        let h = 28 + ecart + entete + (d == nil ? 0 : ecart + segment) + ecart + lignesH + ecart + pied + 22
        setFrameSize(NSSize(width: largeur, height: h))
        setFrameOrigin(NSPoint(x: centre.x - largeur / 2, y: centre.y - h / 2))
        voile.frame = bounds
        // l'en-tête : le titre et la phrase à gauche, l'icône à droite
        var y = h - 28 - ecart
        icone.frame = NSRect(x: largeur - marge - 60.5, y: y - 60.5, width: 60.5, height: 60.5)
        titre.frame = NSRect(x: marge, y: y - 7 - 29, width: interieur - 70, height: 29)
        sousTitre.frame = NSRect(x: marge, y: y - 7 - 29 - 2 - 16, width: interieur - 70, height: 16)
        y -= entete
        if d != nil {
            y -= ecart
            difficulte.frame = NSRect(x: marge, y: y - segment, width: interieur, height: segment)
            y -= segment
        }
        y -= ecart
        for c in choix {
            let l = Ligne(c, frame: NSRect(x: marge, y: y - ligne, width: interieur, height: ligne))
            l.survol = { [weak self] in self?.choisir(c) }
            l.clic = { [weak self] in self?.valider?(c) }
            addSubview(l)
            lignes.append(l)
            y -= ligne + 6
        }
        // le pied : un filet, « Touches à connaître », les commandes
        let basPied: CGFloat = 22
        filet.frame = NSRect(x: marge, y: basPied + pied - 0.5, width: interieur, height: 0.5)
        aTitre.frame = NSRect(x: marge, y: basPied + pied - 12 - 14, width: interieur, height: 14)
        aide.frame = NSRect(x: marge, y: basPied, width: interieur, height: 14)
        // la police du Mac est plus large qu'Inter (le Figma) : les commandes prennent la taille qui tient sur la ligne
        var taille: CGFloat = 11
        while taille > 8, (aide.stringValue as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: taille, weight: .medium)])
            .width > interieur - 4 { taille -= 0.25 }
        aide.font = .systemFont(ofSize: taille, weight: .medium)
        choisir(choix[0])
    }

    func choisir(_ c: Choix) {
        choisi = c
        for l in lignes { l.choisie = l.choix == c }
    }

    /// ← → (ou Q D) dans le menu : la difficulté d'à côté, si elle est proposée.
    func difficulteVoisine(_ d: Int) {
        guard !difficulte.isHidden else { return }
        let i = max(0, min(Difficulte.allCases.count - 1, difficulte.choisi + d))
        guard i != difficulte.choisi else { return }
        difficulte.choisi = i
        difficulte.choix?(i)
    }

    func monter() { decaler(-1) }
    func descendre() { decaler(1) }

    private func decaler(_ d: Int) {
        guard let i = choix.firstIndex(of: choisi) else { return }
        choisir(choix[(i + d + choix.count) % choix.count])
    }

    /// Les coins arrondis du verre (un masque étirable, comme le font les panneaux du système).
    private static func arrondi(_ r: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: r * 2 + 1, height: r * 2 + 1), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        image.resizingMode = .stretch
        return image
    }

    /// Le contrôle de la difficulté, au dessin d'Erwan : un rail arrondi (noir à 35 %), le segment choisi plus haut,
    /// en gélule blanche à 22 % ; un clic choisit.
    private final class Segments: NSView {
        let titres: [String]
        var choisi = 1 { didSet { needsDisplay = true } }
        var choix: ((Int) -> Void)?

        init(_ titres: [String]) {
            self.titres = titres
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError() }

        private func cadre(_ i: Int) -> NSRect {
            let l = (bounds.width - 4 - CGFloat(titres.count - 1) * 2) / CGFloat(titres.count)
            return NSRect(x: 2 + CGFloat(i) * (l + 2), y: 2, width: l, height: bounds.height - 4)
        }

        override func draw(_ dirtyRect: NSRect) {
            NSColor(white: 0, alpha: 0.35).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
            let r = cadre(choisi)
            NSColor(white: 1, alpha: 0.22).setFill()
            NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2).fill()
            let attributs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .medium),
                                                            .foregroundColor: NSColor.white]
            for (i, t) in titres.enumerated() {
                let c = cadre(i), s = (t as NSString).size(withAttributes: attributs)
                (t as NSString).draw(at: NSPoint(x: c.midX - s.width / 2, y: c.midY - s.height / 2), withAttributes: attributs)
            }
        }

        override func mouseDown(with event: NSEvent) {
            let p = convert(event.locationInWindow, from: nil)
            guard let i = titres.indices.first(where: { cadre($0).contains(p) }), i != choisi else { return }
            choisi = i
            choix?(i)
        }
    }

    /// Une ligne du menu, au dessin d'Erwan : une gélule pleine largeur, le titre et le raccourci centrés ensemble ; bleue
    /// quand elle est choisie, blanche à 6 % sinon.
    private final class Ligne: NSView {
        let choix: Choix
        var survol: (() -> Void)?
        var clic: (() -> Void)?
        var choisie = false { didSet { needsDisplay = true } }

        init(_ c: Choix, frame: NSRect) {
            choix = c
            super.init(frame: frame)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                           owner: self, userInfo: nil))
        }

        required init?(coder: NSCoder) { fatalError() }

        override func draw(_ dirtyRect: NSRect) {
            (choisie ? NSColor.systemBlue : NSColor(white: 1, alpha: 0.06)).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
            let t = NSAttributedString(string: choix.titre, attributes: [
                .font: NSFont.systemFont(ofSize: 16, weight: .semibold), .foregroundColor: NSColor(white: 1, alpha: choisie ? 1 : 0.9)])
            let r = NSAttributedString(string: choix.raccourci, attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor(white: 1, alpha: choisie ? 0.75 : 0.5)])
            let ecart: CGFloat = r.length > 0 ? 8 : 0
            let lt = t.size().width, lr = r.size().width
            let x = (bounds.width - lt - ecart - lr) / 2
            t.draw(at: NSPoint(x: x, y: (bounds.height - t.size().height) / 2))
            r.draw(at: NSPoint(x: x + lt + ecart, y: (bounds.height - r.size().height) / 2))
        }

        override func mouseEntered(with event: NSEvent) { survol?() }
        override func mouseDown(with event: NSEvent) { clic?() }
    }
}
