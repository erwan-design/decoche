import AppKit

/// Le mini menu du jeu (Erwan : « quand je clique sur l'icône, un mini menu avec un bouton Jouer, et pareil quand la
/// partie est perdue ») : un panneau de verre au milieu de l'écran, comme un panneau du Mac, avec l'icône du jeu.
/// Trois moments : l'accueil (Jouer), la pause d'échap (Reprendre, Recommencer), la fin (Rejouer) ; Fermer partout
/// (Erwan : « quitter ne devrait pas enlever l'app du Dock, juste fermer » : le jeu s'efface, Décoche reste dans le Dock).
/// ↑ ↓ (ou Z S) pour choisir, espace ou entrée pour valider ; la souris marche aussi (survol et clic).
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
    private let icone = NSImageView()
    private let titre = NSTextField(labelWithString: "DÉCOCHE")
    private let sousTitre = NSTextField(labelWithString: "")
    private let aide = NSTextField(labelWithString: Clavier.aide)
    private let difficulte = NSSegmentedControl(labels: Difficulte.allCases.map(\.titre), trackingMode: .selectOne, target: nil,
                                                action: nil)
    private let largeur: CGFloat = 380

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 380, height: 300))
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        appearance = NSAppearance(named: .vibrantDark)
        maskImage = MenuPause.arrondi(22)
        icone.image = NSApp.applicationIconImage
        titre.font = .systemFont(ofSize: 24, weight: .heavy)
        titre.alignment = .center
        sousTitre.font = .systemFont(ofSize: 13, weight: .medium)
        sousTitre.textColor = .secondaryLabelColor
        sousTitre.alignment = .center
        aide.font = .systemFont(ofSize: 12, weight: .medium)
        aide.textColor = .tertiaryLabelColor
        aide.alignment = .center
        difficulte.target = self
        difficulte.action = #selector(choixDifficulte)
        difficulte.segmentStyle = .rounded
        for v in [icone, titre, sousTitre, aide, difficulte] { addSubview(v) }
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Ouvre le menu sur ces choix (le premier est choisi), avec ce sous-titre ; le panneau prend la hauteur qu'il faut
    /// et reste centré sur `centre`. Avec `difficulte`, le contrôle segmenté de la difficulté (avant une partie).
    func montrer(_ texte: String, _ choix: [Choix], centre: NSPoint, difficulte d: Difficulte? = nil) {
        self.choix = choix
        sousTitre.stringValue = texte
        for l in lignes { l.removeFromSuperview() }
        lignes = []
        difficulte.isHidden = d == nil
        if let d { difficulte.selectedSegment = d.rawValue }
        let segment: CGFloat = d == nil ? 0 : 28 + 18
        let h: CGFloat = 26 + 72 + 8 + 30 + 20 + 18 + segment + CGFloat(choix.count) * 50 + 34 + 34
        setFrameSize(NSSize(width: largeur, height: h))
        setFrameOrigin(NSPoint(x: centre.x - largeur / 2, y: centre.y - h / 2))
        var y = h - 26
        icone.frame = NSRect(x: (largeur - 72) / 2, y: y - 72, width: 72, height: 72)
        y -= 72 + 8
        titre.frame = NSRect(x: 0, y: y - 30, width: largeur, height: 30)
        y -= 30
        sousTitre.frame = NSRect(x: 0, y: y - 20, width: largeur, height: 20)
        y -= 20 + 18
        if d != nil {
            difficulte.sizeToFit()
            let l = max(difficulte.frame.width, largeur - 120)
            for i in 0..<Difficulte.allCases.count { difficulte.setWidth((l - 8) / 3, forSegment: i) }
            difficulte.frame = NSRect(x: (largeur - l) / 2, y: y - 28, width: l, height: 28)
            y -= segment
        }
        for c in choix {
            let l = Ligne(c, frame: NSRect(x: 28, y: y - 44, width: largeur - 56, height: 44))
            l.survol = { [weak self] in self?.choisir(c) }
            l.clic = { [weak self] in self?.valider?(c) }
            addSubview(l)
            lignes.append(l)
            y -= 50
        }
        aide.frame = NSRect(x: 0, y: 22, width: largeur, height: 18)
        choisir(choix[0])
    }

    func choisir(_ c: Choix) {
        choisi = c
        for l in lignes { l.choisie = l.choix == c }
    }

    /// ← → (ou Q D) dans le menu : la difficulté d'à côté, si elle est proposée.
    func difficulteVoisine(_ d: Int) {
        guard !difficulte.isHidden else { return }
        let i = max(0, min(Difficulte.allCases.count - 1, difficulte.selectedSegment + d))
        guard i != difficulte.selectedSegment else { return }
        difficulte.selectedSegment = i
        choixDifficulte()
    }

    @objc private func choixDifficulte() {
        if let d = Difficulte(rawValue: difficulte.selectedSegment) { changerDifficulte?(d) }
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

    /// Une ligne du menu : son titre, son raccourci, et le surlignage de la couleur d'accent quand elle est choisie.
    private final class Ligne: NSView {
        let choix: Choix
        var survol: (() -> Void)?
        var clic: (() -> Void)?
        var choisie = false {
            didSet {
                needsDisplay = true
                titre.textColor = choisie ? .white : .labelColor
                raccourci.textColor = choisie ? NSColor.white.withAlphaComponent(0.75) : .secondaryLabelColor
            }
        }
        private let titre: NSTextField
        private let raccourci: NSTextField

        init(_ c: Choix, frame: NSRect) {
            choix = c
            titre = NSTextField(labelWithString: c.titre)
            raccourci = NSTextField(labelWithString: c.raccourci)
            super.init(frame: frame)
            titre.font = .systemFont(ofSize: 16, weight: .semibold)
            titre.frame = NSRect(x: 16, y: (frame.height - 22) / 2, width: frame.width - 100, height: 22)
            raccourci.font = .systemFont(ofSize: 13, weight: .medium)
            raccourci.textColor = .secondaryLabelColor
            raccourci.alignment = .right
            raccourci.frame = NSRect(x: frame.width - 96, y: (frame.height - 18) / 2, width: 80, height: 18)
            addSubview(titre)
            addSubview(raccourci)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                           owner: self, userInfo: nil))
        }

        required init?(coder: NSCoder) { fatalError() }

        override func draw(_ dirtyRect: NSRect) {
            guard choisie else { return }
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10).fill()
        }

        override func mouseEntered(with event: NSEvent) { survol?() }
        override func mouseDown(with event: NSEvent) { clic?() }
    }
}
