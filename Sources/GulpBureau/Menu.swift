import AppKit

/// Le menu d'échap (Erwan : « une sorte de menu plus clair pour échap le jeu ») : un panneau de verre au milieu de
/// l'écran, comme un panneau du Mac, avec l'icône du jeu. ↑ ↓ pour choisir, espace ou entrée pour valider, échap pour
/// reprendre ; la souris marche aussi (survol et clic).
final class MenuPause: NSVisualEffectView {
    enum Choix: Int, CaseIterable {
        case reprendre, recommencer, quitter
        var titre: String { ["Reprendre", "Recommencer", "Quitter GULP"][rawValue] }
        var raccourci: String { ["échap", "", "⌘Q"][rawValue] }
    }

    var valider: ((Choix) -> Void)?
    private(set) var choisi = Choix.reprendre
    private var lignes: [Ligne] = []
    private let sousTitre = NSTextField(labelWithString: "")

    init() {
        let w: CGFloat = 380, h: CGFloat = 392
        super.init(frame: NSRect(x: 0, y: 0, width: w, height: h))
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        appearance = NSAppearance(named: .vibrantDark)
        maskImage = MenuPause.arrondi(22)

        var y = h - 26
        let icone = NSImageView(frame: NSRect(x: (w - 72) / 2, y: y - 72, width: 72, height: 72))
        icone.image = NSApp.applicationIconImage
        addSubview(icone)
        y -= 72 + 8
        let titre = NSTextField(labelWithString: "GULP")
        titre.font = .systemFont(ofSize: 24, weight: .heavy)
        titre.alignment = .center
        titre.frame = NSRect(x: 0, y: y - 30, width: w, height: 30)
        addSubview(titre)
        y -= 30
        sousTitre.font = .systemFont(ofSize: 13, weight: .medium)
        sousTitre.textColor = .secondaryLabelColor
        sousTitre.alignment = .center
        sousTitre.frame = NSRect(x: 0, y: y - 20, width: w, height: 20)
        addSubview(sousTitre)
        y -= 20 + 18
        for c in Choix.allCases {
            let l = Ligne(c, frame: NSRect(x: 28, y: y - 44, width: w - 56, height: 44))
            l.survol = { [weak self] in self?.choisir(c) }
            l.clic = { [weak self] in self?.valider?(c) }
            addSubview(l)
            lignes.append(l)
            y -= 44 + 6
        }
        let aide = NSTextField(labelWithString: "← →  bouger    ↑  sauter    espace  lancer un curseur")
        aide.font = .systemFont(ofSize: 12, weight: .medium)
        aide.textColor = .tertiaryLabelColor
        aide.alignment = .center
        aide.frame = NSRect(x: 0, y: 22, width: w, height: 18)
        addSubview(aide)
        choisir(.reprendre)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Le sous-titre dit où en est la partie (« Pause », « Encoche libérée », « À la corbeille ») ; partie finie, la
    /// première ligne devient « Rejouer ».
    func montrer(_ texte: String, fini: Bool) {
        sousTitre.stringValue = texte
        lignes[0].renommer(fini ? "Rejouer" : Choix.reprendre.titre)
        choisir(.reprendre)
    }

    func choisir(_ c: Choix) {
        choisi = c
        for l in lignes { l.choisie = l.choix == c }
    }

    func monter() { choisir(Choix(rawValue: (choisi.rawValue + Choix.allCases.count - 1) % Choix.allCases.count)!) }
    func descendre() { choisir(Choix(rawValue: (choisi.rawValue + 1) % Choix.allCases.count)!) }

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

        func renommer(_ t: String) { titre.stringValue = t }

        override func mouseEntered(with event: NSEvent) { survol?() }
        override func mouseDown(with event: NSEvent) { clic?() }
    }
}
