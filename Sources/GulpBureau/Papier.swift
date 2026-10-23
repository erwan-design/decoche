import SpriteKit

/// Le fond d'écran, découpé en gros pixels : il vit dans la fenêtre posée juste au-dessus du vrai fond, sous les
/// icônes du bureau, le Dock et la barre des menus. Un pixel mangé laisse le vide (noir) ; recraché, il revient.
final class ScenePapier: SKScene {
    let cote: CGFloat
    let colonnes: Int
    let rangees: Int
    let texture: SKTexture
    private(set) var tuiles: [SKSpriteNode] = []
    /// Ce qui reste du fond (vrai : le pixel est là).
    private(set) var present: [Bool] = []
    private(set) var restants = 0

    init(bureau: Bureau) {
        // des pixels bien visibles : une centaine de colonnes, jamais moins de 20 pt
        cote = max(20, (bureau.taille.width / 110).rounded())
        colonnes = Int((bureau.taille.width / cote).rounded(.up))
        rangees = Int((bureau.taille.height / cote).rounded(.up))
        texture = SKTexture(cgImage: bureau.fond)
        texture.filteringMode = .linear
        super.init(size: bureau.taille)
        backgroundColor = .black
        scaleMode = .resizeFill
        let W = bureau.taille.width, H = bureau.taille.height
        for r in 0..<rangees {
            for c in 0..<colonnes {
                let x = CGFloat(c) * cote, y = CGFloat(r) * cote
                let w = min(cote, W - x), h = min(cote, H - y)
                let rect = CGRect(x: x / W, y: y / H, width: w / W, height: h / H)
                let t = SKSpriteNode(texture: SKTexture(rect: rect, in: texture), size: CGSize(width: w, height: h))
                t.anchorPoint = .zero
                t.position = CGPoint(x: x, y: y)
                addChild(t)
                tuiles.append(t)
            }
        }
        present = Array(repeating: true, count: tuiles.count)
        restants = tuiles.count
    }

    required init?(coder: NSCoder) { fatalError() }

    var total: Int { tuiles.count }
    /// La part du fond qui reste (1 → 0).
    var reste: Double { Double(restants) / Double(max(1, total)) }

    func indice(_ c: Int, _ r: Int) -> Int? {
        guard c >= 0, r >= 0, c < colonnes, r < rangees else { return nil }
        return r * colonnes + c
    }
    func colonneRangee(_ i: Int) -> (Int, Int) { (i % colonnes, i / colonnes) }
    func centre(_ i: Int) -> CGPoint {
        let t = tuiles[i]
        return CGPoint(x: t.position.x + t.size.width / 2, y: t.position.y + t.size.height / 2)
    }
    func indiceSous(_ p: CGPoint) -> Int? { indice(Int(p.x / cote), Int(p.y / cote)) }

    func manger(_ i: Int) {
        guard present[i] else { return }
        present[i] = false
        tuiles[i].isHidden = true
        restants -= 1
    }

    func rendre(_ i: Int) {
        guard !present[i] else { return }
        present[i] = true
        tuiles[i].isHidden = false
        restants += 1
    }
}
