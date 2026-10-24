// L'icône de Décoche (ex-GULP · Bureau), dessinée en code. Le héros garde la vraie tête du Finder (Erwan :
// « j'aimerais garder le design de l'app Finder »), tirée du Mac qui dessine l'icône.
// Trois propositions (24/10) :
//   duel      un bureau au coucher du soleil, le monstre qui pend de l'encoche, le héros sur le Dock qui lui lance un curseur
//   finder    l'icône du Finder elle-même, mordue par le haut par le monstre de l'encoche, un curseur qui file vers lui
//   mascotte  le héros en grand, en plein lancer, sur un bureau de nuit ; le monstre guette depuis l'encoche
// Erwan préfère le 2 ; ses variantes : finder-guette (l'encoche et deux yeux), finder-riposte (sourcils froncés, des
// curseurs, un planté dans lui), finder-fusion (le noir coule sur le visage). Puis le 1 aussi : duel-nuit, duel-action
// (en plein saut, trois curseurs), duel-gros-plan (plus grand, pour le 32 px), duel-jour. Le gros plan retenu, « trop
// gentil » : gros-plan-menace (sourcils, dents), gros-plan-furieux (yeux rouges, ciel d'orage), gros-plan-ombre.
// Erwan a choisi le gros plan d'origine (24/10), puis l'a voulu sur le fond neutre du bureau clair : duel-gros-plan-neutre,
// l'icône par défaut.
// Usage : swift outils/icone.swift Ressources [duel|finder|mascotte|finder-guette|finder-riposte|finder-fusion|toutes]
//   une proposition → Ressources/icone-1024.png et Ressources/AppIcon.icns ; toutes → Ressources/propositions/*.png
import AppKit

let args = CommandLine.arguments
let dossier = URL(fileURLWithPath: args.count > 1 ? args[1] : "Ressources")
let choix = args.count > 2 ? args[2] : "duel-gros-plan-neutre"
let S: CGFloat = 1024
let espace = CGColorSpace(name: CGColorSpace.sRGB)!
let cadre = CGRect(x: 100, y: 100, width: 824, height: 824)

func couleur(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

/// La forme des icônes du Mac : un « squircle » (superellipse), dans la grille de 824 pt au centre de 1024.
func squircle(_ r: CGRect) -> CGPath {
    let p = CGMutablePath()
    let n: CGFloat = 5
    let a = r.width / 2, b = r.height / 2, cx = r.midX, cy = r.midY
    for i in 0...360 {
        let t = CGFloat(i) / 360 * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = cx + a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n)
        let y = cy + b * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n)
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath()
    return p
}

/// L'icône du Finder de ce Mac, en grand (avec sa marge transparente : le visage occupe ~80 % du carré).
let finder: CGImage = {
    let i = NSWorkspace.shared.icon(forFile: "/System/Library/CoreServices/Finder.app")
    var r = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    return i.cgImage(forProposedRect: &r, context: nil, hints: nil)!
}()

// MARK: Les morceaux

func ciel(_ ctx: CGContext, _ teintes: [UInt32], _ lieux: [CGFloat]) {
    let g = CGGradient(colorsSpace: espace, colors: teintes.map { couleur($0) } as CFArray, locations: lieux)!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: cadre.maxY), end: CGPoint(x: 0, y: cadre.minY), options: [])
}

func collines(_ ctx: CGContext, _ teintes: [(CGFloat, CGColor)]) {
    for (h, c) in teintes {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: cadre.minX, y: cadre.minY))
        p.addLine(to: CGPoint(x: cadre.minX, y: cadre.minY + h))
        p.addCurve(to: CGPoint(x: cadre.maxX, y: cadre.minY + h - 40),
                   control1: CGPoint(x: cadre.minX + 300, y: cadre.minY + h + 90), control2: CGPoint(x: cadre.maxX - 260, y: cadre.minY + h - 120))
        p.addLine(to: CGPoint(x: cadre.maxX, y: cadre.minY))
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(c)
        ctx.fillPath()
    }
}

/// Le monstre : il pend de l'encoche (du bord haut jusqu'à `bas`), ses yeux regardent vers `regard`.
func monstre(_ ctx: CGContext, encoche: CGFloat, tete: CGFloat, bas: CGFloat, yeux: CGFloat, oeil: CGFloat,
             regard: CGVector, bouche: Bool = true, ombre: Bool = false, fache: Bool = false,
             coulures: [(CGFloat, CGFloat)] = [], dents: Bool = false, rouges: Bool = false) {
    let haut = cadre.maxY + 10, cx = S / 2
    let m = CGMutablePath()
    m.move(to: CGPoint(x: cx - encoche, y: haut))
    m.addCurve(to: CGPoint(x: cx - tete, y: (haut + bas) / 2 - 10),
               control1: CGPoint(x: cx - encoche, y: haut - 50), control2: CGPoint(x: cx - tete, y: haut - 60))
    m.addCurve(to: CGPoint(x: cx, y: bas),
               control1: CGPoint(x: cx - tete, y: bas + 36), control2: CGPoint(x: cx - tete * 0.55, y: bas))
    m.addCurve(to: CGPoint(x: cx + tete, y: (haut + bas) / 2 - 10),
               control1: CGPoint(x: cx + tete * 0.55, y: bas), control2: CGPoint(x: cx + tete, y: bas + 36))
    m.addCurve(to: CGPoint(x: cx + encoche, y: haut),
               control1: CGPoint(x: cx + tete, y: haut - 60), control2: CGPoint(x: cx + encoche, y: haut - 50))
    m.closeSubpath()
    ctx.saveGState()
    if ombre { ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: couleur(0x000000, 0.45)) }
    ctx.addPath(m)
    // ses coulures : (décalage depuis le centre, longueur), chacune finie par une goutte
    for (dx, l) in coulures {
        let w: CGFloat = 34
        let x = cx + dx
        let y0 = bas + 60 - abs(dx) * 0.35
        ctx.addPath(CGPath(roundedRect: CGRect(x: x - w / 2, y: y0 - l, width: w, height: l + 20), cornerWidth: w / 2, cornerHeight: w / 2, transform: nil))
        ctx.addEllipse(in: CGRect(x: x - w * 0.75, y: y0 - l - w * 0.9, width: w * 1.5, height: w * 1.6))
    }
    ctx.setFillColor(couleur(0x000000))
    ctx.fillPath()
    ctx.restoreGState()
    for s: CGFloat in [-1, 1] {
        let o = CGPoint(x: cx + s * oeil * 2.2, y: yeux)
        if rouges {
            // des yeux rouges qui luisent, la pupille fendue
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: oeil * 1.2, color: couleur(0xFF2A1A, 0.9))
            ctx.setFillColor(couleur(0xFF3B1F))
            ctx.fillEllipse(in: CGRect(x: o.x - oeil, y: o.y - oeil, width: oeil * 2, height: oeil * 2))
            ctx.restoreGState()
            ctx.setFillColor(couleur(0xFFD23F, 0.85))
            ctx.fillEllipse(in: CGRect(x: o.x - oeil * 0.55, y: o.y - oeil * 0.55, width: oeil * 1.1, height: oeil * 1.1))
            ctx.setFillColor(couleur(0x000000))
            ctx.fillEllipse(in: CGRect(x: o.x - oeil * 0.16 + regard.dx * oeil * 0.25, y: o.y - oeil * 0.8, width: oeil * 0.32, height: oeil * 1.6))
        } else {
            ctx.setFillColor(couleur(0xFFFFFF))
            ctx.fillEllipse(in: CGRect(x: o.x - oeil, y: o.y - oeil, width: oeil * 2, height: oeil * 2))
            ctx.setFillColor(couleur(0x000000))
            let p = oeil * 0.47
            ctx.fillEllipse(in: CGRect(x: o.x - p + regard.dx * oeil * 0.3, y: o.y - p + regard.dy * oeil * 0.36, width: p * 2, height: p * 2))
        }
    }
    if fache {
        // les paupières froncées : le haut de chaque œil, côté intérieur, coupé en biais
        for s: CGFloat in [-1, 1] {
            let o = CGPoint(x: cx + s * oeil * 2.2, y: yeux)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: o.x - s * oeil * 1.4, y: o.y + oeil * 0.05))
            p.addLine(to: CGPoint(x: o.x + s * oeil * 1.3, y: o.y + oeil * 1.05))
            p.addLine(to: CGPoint(x: o.x - s * oeil * 1.4, y: o.y + oeil * 1.4))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.setFillColor(couleur(0x000000))
            ctx.fillPath()
        }
    }
    if dents {
        // une gueule en croissant, pleine de dents
        let l = oeil * 3.4, h = oeil * 1.25, y = yeux - oeil * 2.1
        let g = CGMutablePath()
        g.move(to: CGPoint(x: cx - l / 2, y: y))
        g.addQuadCurve(to: CGPoint(x: cx + l / 2, y: y), control: CGPoint(x: cx, y: y + h * 0.25))
        g.addQuadCurve(to: CGPoint(x: cx - l / 2, y: y), control: CGPoint(x: cx, y: y - h * 1.5))
        ctx.addPath(g)
        ctx.setFillColor(couleur(0x5A0A14))
        ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(g)
        ctx.clip()
        ctx.setFillColor(couleur(0xFFFFFF))
        let n = 7
        for i in 0..<n {
            let x0 = cx - l / 2 + CGFloat(i) * l / CGFloat(n)
            let d = CGMutablePath()
            d.move(to: CGPoint(x: x0, y: y + h))
            d.addLine(to: CGPoint(x: x0 + l / CGFloat(n), y: y + h))
            d.addLine(to: CGPoint(x: x0 + l / CGFloat(n) / 2, y: y - h * 0.42))
            d.closeSubpath()
            ctx.addPath(d)
        }
        ctx.fillPath()
        for i in 0..<(n - 2) {
            let x0 = cx - l / 2 + CGFloat(i + 1) * l / CGFloat(n)
            let d = CGMutablePath()
            d.move(to: CGPoint(x: x0, y: y - h * 1.2))
            d.addLine(to: CGPoint(x: x0 + l / CGFloat(n), y: y - h * 1.2))
            d.addLine(to: CGPoint(x: x0 + l / CGFloat(n) / 2, y: y - h * 0.55))
            d.closeSubpath()
            ctx.addPath(d)
        }
        ctx.fillPath()
        ctx.restoreGState()
    } else if bouche {
        ctx.setFillColor(couleur(0xFF4D3D))
        ctx.fillEllipse(in: CGRect(x: cx - oeil * 0.8, y: yeux - oeil * 2.2, width: oeil * 1.6, height: oeil * 0.6))
    }
}

func dock(_ ctx: CGContext, _ r: CGRect, clair: Bool = false) {
    ctx.addPath(CGPath(roundedRect: r, cornerWidth: 30, cornerHeight: 30, transform: nil))
    ctx.setFillColor(couleur(0xFFFFFF, clair ? 0.62 : 0.32))
    ctx.fillPath()
    if clair {
        ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 1.5, dy: 1.5), cornerWidth: 30, cornerHeight: 30, transform: nil))
        ctx.setStrokeColor(couleur(0x000000, 0.1))
        ctx.setLineWidth(3)
        ctx.strokePath()
    }
    let n = 5, cote = r.height - 32
    let pas = (r.width - 52 - cote) / CGFloat(n - 1)
    for (i, c) in [0x34C759, 0xFF9F0A, 0x0A84FF, 0xFF375F, 0xBF5AF2].enumerated() {
        let t = CGRect(x: r.minX + 26 + CGFloat(i) * pas, y: r.minY + 16, width: cote, height: cote)
        ctx.addPath(CGPath(roundedRect: t, cornerWidth: cote * 0.25, cornerHeight: cote * 0.25, transform: nil))
        ctx.setFillColor(couleur(UInt32(c)))
        ctx.fillPath()
    }
}

func tuile(_ ctx: CGContext, _ r: CGRect, _ c: CGColor, _ angle: CGFloat = 0) {
    ctx.saveGState()
    ctx.translateBy(x: r.midX, y: r.midY)
    ctx.rotate(by: angle)
    ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 12, color: couleur(0x000000, 0.35))
    let local = CGRect(x: -r.width / 2, y: -r.height / 2, width: r.width, height: r.height)
    ctx.addPath(CGPath(roundedRect: local, cornerWidth: r.width * 0.24, cornerHeight: r.height * 0.24, transform: nil))
    ctx.setFillColor(c)
    ctx.fillPath()
    ctx.restoreGState()
}

/// Le héros, comme en jeu : la tête Finder, le corps en tuiles d'apps, le bras droit levé (il lance). `k` : l'échelle
/// (1 = la tête fait 150 de côté visible), `pied` : là où il se tient, `bond` : jambes repliées (en plein saut).
func heros(_ ctx: CGContext, x hx: CGFloat, pied: CGFloat, k: CGFloat, bond: CGFloat = 0) {
    let j: CGFloat = 58 * k
    tuile(ctx, CGRect(x: hx - 66 * k - bond * 10 * k, y: pied + bond * 14 * k, width: j, height: j), couleur(0xFF375F), 0.08 + bond * 0.5)
    tuile(ctx, CGRect(x: hx + 8 * k + bond * 10 * k, y: pied + bond * 4 * k, width: j, height: j), couleur(0xBF5AF2), -0.08 - bond * 0.6)
    tuile(ctx, CGRect(x: hx - 112 * k, y: pied + 92 * k, width: 56 * k, height: 56 * k), couleur(0x34C759), -0.35)
    let torse = CGRect(x: hx - 58 * k, y: pied + 52 * k, width: 116 * k, height: 106 * k)
    tuile(ctx, torse, couleur(0xF2F2F7))
    let points = [0xFF3B30, 0xFF9F0A, 0x34C759, 0x0A84FF, 0xBF5AF2, 0xFF375F, 0x5AC8FA, 0xFFD60A, 0x30D158]
    for (i, c) in points.enumerated() {
        let x = torse.minX + 24 * k + CGFloat(i % 3) * 30 * k, y = torse.maxY - 32 * k - CGFloat(i / 3) * 28 * k
        ctx.setFillColor(couleur(UInt32(c)))
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: 18 * k, height: 18 * k), cornerWidth: 5 * k, cornerHeight: 5 * k, transform: nil))
        ctx.fillPath()
    }
    tuile(ctx, CGRect(x: hx + 66 * k, y: pied + 196 * k, width: 56 * k, height: 56 * k), couleur(0xFF9F0A), 0.5)
    // la tête : la vraie icône du Finder (sa marge transparente comprise)
    let c: CGFloat = 188 * k
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6 * k), blur: 14 * k, color: couleur(0x000000, 0.3))
    ctx.draw(finder, in: CGRect(x: hx - c / 2, y: pied + 224 * k - c / 2, width: c, height: c))
    ctx.restoreGState()
}

/// Le curseur du Mac, pointe en `pointe`, à l'échelle `e`, avec sa traînée.
func curseur(_ ctx: CGContext, pointe: CGPoint, e: CGFloat, trainee: Bool = true, angle: CGFloat = 0) {
    ctx.saveGState()
    ctx.translateBy(x: pointe.x, y: pointe.y)
    ctx.rotate(by: angle)
    ctx.translateBy(x: -pointe.x, y: -pointe.y)
    defer { ctx.restoreGState() }
    if trainee {
        ctx.setStrokeColor(couleur(0xFFFFFF, 0.6))
        ctx.setLineWidth(e * 1.15)
        ctx.setLineCap(.round)
        for k: CGFloat in [0, 1, 2] {
            let a = CGPoint(x: pointe.x + e * (3 + k * 2.4), y: pointe.y - e * (13 + k * 0.7))
            ctx.move(to: a)
            ctx.addLine(to: CGPoint(x: a.x + e * 2.6, y: a.y - e * 4.2))
            ctx.strokePath()
        }
    }
    ctx.saveGState()
    ctx.translateBy(x: pointe.x - e, y: pointe.y + e)
    ctx.scaleBy(x: e, y: -e)
    let fleche: [CGPoint] = [CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 17), CGPoint(x: 4.6, y: 13.6), CGPoint(x: 7.2, y: 19.6),
                             CGPoint(x: 9.6, y: 18.6), CGPoint(x: 7, y: 12.8), CGPoint(x: 12, y: 12.8)]
    ctx.addLines(between: fleche)
    ctx.closePath()
    ctx.setFillColor(couleur(0x000000))
    ctx.setStrokeColor(couleur(0xFFFFFF))
    ctx.setLineWidth(1.5)
    ctx.setLineJoin(.round)
    ctx.drawPath(using: .fillStroke)
    ctx.restoreGState()
}

func toile() -> CGContext {
    CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: espace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// Le cadre d'une icône du Mac : son ombre portée, le contenu découpé dans le squircle, un reflet, le bord.
func icone(_ contenu: (CGContext) -> Void) -> CGImage {
    let ctx = toile()
    let forme = squircle(cadre)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: couleur(0x000000, 0.35))
    ctx.addPath(forme)
    ctx.setFillColor(couleur(0x23358F))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(forme)
    ctx.clip()
    contenu(ctx)
    let reflet = CGGradient(colorsSpace: espace, colors: [couleur(0xFFFFFF, 0.2), couleur(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(reflet, start: CGPoint(x: 0, y: cadre.maxY), end: CGPoint(x: 0, y: cadre.midY + 120), options: [])
    ctx.restoreGState()
    ctx.addPath(forme)
    ctx.setStrokeColor(couleur(0xFFFFFF, 0.18))
    ctx.setLineWidth(3)
    ctx.strokePath()
    return ctx.makeImage()!
}

// MARK: Les trois propositions

func duel() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xFFB86B, 0xE77FA6, 0x6B5BC4, 0x23358F], [0, 0.38, 0.68, 1])
        collines(ctx, [(330, couleur(0x3A3C8E, 0.55)), (250, couleur(0x1E2A6E, 0.7))])
        monstre(ctx, encoche: 140, tete: 190, bas: 640, yeux: 744, oeil: 34, regard: CGVector(dx: 0.6, dy: -0.8))
        let d = CGRect(x: 230, y: 150, width: 564, height: 96)
        dock(ctx, d)
        heros(ctx, x: 470, pied: d.maxY + 2, k: 1)
        curseur(ctx, pointe: CGPoint(x: 596, y: 634), e: 8.5)
    }
}

func finderMordu() -> CGImage {
    let ctx = toile()
    // l'icône du Finder elle-même, à sa taille
    ctx.draw(finder, in: CGRect(x: 0, y: 0, width: S, height: S))
    ctx.saveGState()
    ctx.addPath(squircle(cadre.insetBy(dx: 2, dy: 2)))
    ctx.clip()
    monstre(ctx, encoche: 120, tete: 168, bas: 702, yeux: 790, oeil: 30, regard: CGVector(dx: 0.7, dy: -0.7), ombre: true)
    curseur(ctx, pointe: CGPoint(x: 716, y: 772), e: 6.2)
    ctx.restoreGState()
    return ctx.makeImage()!
}

/// Les variantes du duel (Erwan : « fais 4 variantes de celle-là »).
func etoiles(_ ctx: CGContext, _ points: [(CGFloat, CGFloat, CGFloat)]) {
    for (x, y, r) in points {
        ctx.setFillColor(couleur(0xFFFFFF, 0.75))
        ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
}

/// La nuit : le même duel sous la lune.
func duelNuit() -> CGImage {
    icone { ctx in
        ciel(ctx, [0x2B3380, 0x1D2260, 0x0D1030], [0, 0.55, 1])
        etoiles(ctx, [(200, 820, 5), (790, 840, 4), (850, 700, 3), (170, 640, 3), (300, 900, 3), (720, 560, 2.5)])
        // la lune
        ctx.setFillColor(couleur(0xFFF4C8))
        ctx.fillEllipse(in: CGRect(x: 170, y: 690, width: 96, height: 96))
        ctx.setFillColor(couleur(0x262D74))
        ctx.fillEllipse(in: CGRect(x: 196, y: 708, width: 92, height: 92))
        collines(ctx, [(330, couleur(0x252A6B, 0.8)), (250, couleur(0x141943, 0.9))])
        monstre(ctx, encoche: 140, tete: 190, bas: 640, yeux: 744, oeil: 34, regard: CGVector(dx: 0.6, dy: -0.8))
        let d = CGRect(x: 230, y: 150, width: 564, height: 96)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 30, color: couleur(0x8FA2FF, 0.6))
        dock(ctx, d)
        ctx.restoreGState()
        heros(ctx, x: 470, pied: d.maxY + 2, k: 1)
        curseur(ctx, pointe: CGPoint(x: 596, y: 634), e: 8.5)
    }
}

/// L'action : le héros en plein saut, le monstre fâché, trois curseurs en l'air.
func duelAction() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xFF9E5E, 0xEE6F9C, 0x7A4FC4, 0x23358F], [0, 0.35, 0.7, 1])
        collines(ctx, [(300, couleur(0x3A3C8E, 0.55)), (230, couleur(0x1E2A6E, 0.7))])
        monstre(ctx, encoche: 140, tete: 190, bas: 660, yeux: 762, oeil: 34, regard: CGVector(dx: 0.3, dy: -0.9), fache: true)
        let d = CGRect(x: 230, y: 130, width: 564, height: 90)
        dock(ctx, d)
        heros(ctx, x: 452, pied: d.maxY + 46, k: 0.95, bond: 1)
        curseur(ctx, pointe: CGPoint(x: 590, y: 650), e: 7.5, angle: 0.15)
        curseur(ctx, pointe: CGPoint(x: 676, y: 560), e: 6, trainee: false, angle: 0.45)
        curseur(ctx, pointe: CGPoint(x: 330, y: 600), e: 5.5, angle: -0.4)
    }
}

/// Le gros plan : le monstre et le héros plus grands, pour se lire en petit.
/// Le gros plan du duel sur le fond neutre du bureau clair de Décoche (Erwan, 24/10 : « mets à jour l'icône avec le fond
/// neutre », après « le branding est trop coloré ») : le ciel gris, les collines grises ; la couleur ne vient que du héros.
func duelGrosPlanNeutre() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xC6CEDA, 0xD9DFE8, 0xEBEEF2, 0xF3F4F6], [0, 0.4, 0.78, 1])
        collines(ctx, [(360, couleur(0xBCC4D0)), (270, couleur(0x9EA8B7))])
        monstre(ctx, encoche: 175, tete: 245, bas: 610, yeux: 738, oeil: 44, regard: CGVector(dx: 0.5, dy: -0.85))
        dock(ctx, CGRect(x: 150, y: 52, width: 724, height: 110), clair: true)
        heros(ctx, x: 455, pied: 150, k: 1.3)
        curseur(ctx, pointe: CGPoint(x: 618, y: 600), e: 9.5)
    }
}

func duelGrosPlan() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xFFB86B, 0xE77FA6, 0x6B5BC4, 0x23358F], [0, 0.4, 0.72, 1])
        monstre(ctx, encoche: 175, tete: 245, bas: 610, yeux: 738, oeil: 44, regard: CGVector(dx: 0.5, dy: -0.85))
        dock(ctx, CGRect(x: 150, y: 52, width: 724, height: 110))
        heros(ctx, x: 455, pied: 150, k: 1.3)
        curseur(ctx, pointe: CGPoint(x: 618, y: 600), e: 9.5)
    }
}

/// Le gros plan, en moins gentil (Erwan : « l'icône 3, mais ça fait trop gentil »).
func grosPlanMenace() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xF27A45, 0xB43C7A, 0x4A2A8C, 0x1A1650], [0, 0.4, 0.72, 1])
        monstre(ctx, encoche: 175, tete: 245, bas: 600, yeux: 744, oeil: 42, regard: CGVector(dx: 0.5, dy: -0.85),
                fache: true, dents: true)
        dock(ctx, CGRect(x: 150, y: 52, width: 724, height: 110))
        heros(ctx, x: 455, pied: 150, k: 1.3)
        curseur(ctx, pointe: CGPoint(x: 618, y: 590), e: 9.5)
    }
}

func grosPlanFurieux() -> CGImage {
    icone { ctx in
        ciel(ctx, [0xD8342C, 0x8E1F52, 0x3A1250, 0x120A2A], [0, 0.38, 0.7, 1])
        monstre(ctx, encoche: 175, tete: 245, bas: 600, yeux: 744, oeil: 42, regard: CGVector(dx: 0.5, dy: -0.85),
                fache: true, dents: true, rouges: true)
        dock(ctx, CGRect(x: 150, y: 52, width: 724, height: 110))
        heros(ctx, x: 455, pied: 150, k: 1.3)
        curseur(ctx, pointe: CGPoint(x: 618, y: 590), e: 9.5)
    }
}

func grosPlanOmbre() -> CGImage {
    icone { ctx in
        ciel(ctx, [0x9C2236, 0x5A1A4E, 0x221244, 0x0C0820], [0, 0.35, 0.68, 1])
        monstre(ctx, encoche: 190, tete: 290, bas: 540, yeux: 712, oeil: 46, regard: CGVector(dx: 0.3, dy: -0.95),
                ombre: true, fache: true, dents: true, rouges: true)
        // son ombre qui tombe sur le héros
        let nuit = CGGradient(colorsSpace: espace, colors: [couleur(0x000000, 0), couleur(0x000000, 0.5), couleur(0x000000, 0)] as CFArray,
                              locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(nuit, start: CGPoint(x: 0, y: 760), end: CGPoint(x: 0, y: 260), options: [])
        dock(ctx, CGRect(x: 150, y: 52, width: 724, height: 110))
        heros(ctx, x: 455, pied: 150, k: 1.18)
        curseur(ctx, pointe: CGPoint(x: 600, y: 520), e: 8.5)
    }
}

/// Le jour : ciel clair, collines vertes, plus gai.
func duelJour() -> CGImage {
    icone { ctx in
        ciel(ctx, [0x5CC2FF, 0x9FDCFF, 0xFFE4A8], [0, 0.55, 1])
        // un soleil doux
        let soleil = CGGradient(colorsSpace: espace, colors: [couleur(0xFFF6C9, 0.95), couleur(0xFFF6C9, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(soleil, startCenter: CGPoint(x: 230, y: 760), startRadius: 0, endCenter: CGPoint(x: 230, y: 760), endRadius: 150, options: [])
        collines(ctx, [(330, couleur(0x5DBB63, 0.85)), (250, couleur(0x2E8B57, 0.95))])
        monstre(ctx, encoche: 140, tete: 190, bas: 640, yeux: 744, oeil: 34, regard: CGVector(dx: 0.6, dy: -0.8))
        let d = CGRect(x: 230, y: 150, width: 564, height: 96)
        dock(ctx, d)
        heros(ctx, x: 470, pied: d.maxY + 2, k: 1)
        curseur(ctx, pointe: CGPoint(x: 596, y: 634), e: 8.5)
    }
}

/// Les variantes du Finder attaqué (Erwan : « j'aime bien l'idée du 2, as-tu des variantes ? »).
func surLeFinder(_ dessus: (CGContext) -> Void) -> CGImage {
    let ctx = toile()
    ctx.draw(finder, in: CGRect(x: 0, y: 0, width: S, height: S))
    ctx.saveGState()
    ctx.addPath(squircle(cadre.insetBy(dx: 2, dy: 2)))
    ctx.clip()
    dessus(ctx)
    ctx.restoreGState()
    return ctx.makeImage()!
}

/// B : il guette. L'encoche noire en haut du Finder, deux yeux qui dépassent, rien d'autre.
func finderGuette() -> CGImage {
    surLeFinder { ctx in
        monstre(ctx, encoche: 165, tete: 182, bas: 812, yeux: 858, oeil: 27, regard: CGVector(dx: 0, dy: -1), bouche: false, ombre: true)
    }
}

/// C : la riposte. Il fronce les sourcils, un curseur planté dans lui, deux autres en route.
func finderRiposte() -> CGImage {
    surLeFinder { ctx in
        monstre(ctx, encoche: 120, tete: 168, bas: 702, yeux: 790, oeil: 30, regard: CGVector(dx: 0.2, dy: -0.9), ombre: true, fache: true)
        curseur(ctx, pointe: CGPoint(x: 600, y: 716), e: 5.2, trainee: false, angle: -0.35)
        curseur(ctx, pointe: CGPoint(x: 724, y: 610), e: 5.8, angle: 0.25)
        curseur(ctx, pointe: CGPoint(x: 330, y: 640), e: 4.8, angle: -0.5)
    }
}

/// D : la fusion. Le noir de l'encoche coule sur le visage du Finder, les yeux dans la coulure.
func finderFusion() -> CGImage {
    surLeFinder { ctx in
        monstre(ctx, encoche: 150, tete: 200, bas: 740, yeux: 806, oeil: 28, regard: CGVector(dx: -0.4, dy: -0.9), ombre: true,
                coulures: [(-150, 70), (-60, 120), (95, 44), (175, 96)])
        curseur(ctx, pointe: CGPoint(x: 716, y: 560), e: 5.6)
    }
}

func mascotte() -> CGImage {
    icone { ctx in
        ciel(ctx, [0x2A2F72, 0x1A1E52, 0x0C0F2B], [0, 0.5, 1])
        // un halo derrière le héros, quelques étoiles
        let halo = CGGradient(colorsSpace: espace, colors: [couleur(0x6C7BFF, 0.55), couleur(0x6C7BFF, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(halo, startCenter: CGPoint(x: 470, y: 430), startRadius: 0, endCenter: CGPoint(x: 470, y: 430), endRadius: 380, options: [])
        for (x, y, r) in [(220.0, 760.0, 5.0), (800, 700, 4), (300, 600, 3), (760, 520, 3), (180, 420, 4), (850, 380, 3)] {
            ctx.setFillColor(couleur(0xFFFFFF, 0.7))
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        // le monstre guette : à peine sorti de l'encoche, ses yeux seulement
        monstre(ctx, encoche: 150, tete: 175, bas: 828, yeux: 866, oeil: 24, regard: CGVector(dx: -0.5, dy: -0.9), bouche: false)
        heros(ctx, x: 452, pied: 150, k: 1.55, bond: 1)
        curseur(ctx, pointe: CGPoint(x: 640, y: 790), e: 9)
    }
}

// MARK: L'écriture

func ecrire(_ image: CGImage, _ cote: Int, _ url: URL) {
    let ctx = CGContext(data: nil, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: cote, height: cote))
    try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: url)
}

let propositions: [String: () -> CGImage] = ["duel": duel, "finder": finderMordu, "mascotte": mascotte,
                                             "finder-guette": finderGuette, "finder-riposte": finderRiposte, "finder-fusion": finderFusion,
                                             "duel-nuit": duelNuit, "duel-action": duelAction, "duel-gros-plan": duelGrosPlan,
                                             "duel-gros-plan-neutre": duelGrosPlanNeutre,
                                             "duel-jour": duelJour, "gros-plan-menace": grosPlanMenace,
                                             "gros-plan-furieux": grosPlanFurieux, "gros-plan-ombre": grosPlanOmbre]
try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
if choix == "toutes" {
    let d = dossier.appendingPathComponent("propositions")
    try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    for (nom, f) in propositions { ecrire(f(), 1024, d.appendingPathComponent("\(nom).png")) }
    print("propositions : \(d.path)")
} else {
    guard let f = propositions[choix] else { print("inconnue : \(choix)"); exit(1) }
    let image = f()
    ecrire(image, 1024, dossier.appendingPathComponent("icone-1024.png"))
    let jeu = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: jeu)
    try! FileManager.default.createDirectory(at: jeu, withIntermediateDirectories: true)
    for c in [16, 32, 128, 256, 512] {
        ecrire(image, c, jeu.appendingPathComponent("icon_\(c)x\(c).png"))
        ecrire(image, c * 2, jeu.appendingPathComponent("icon_\(c)x\(c)@2x.png"))
    }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    p.arguments = ["-c", "icns", jeu.path, "-o", dossier.appendingPathComponent("AppIcon.icns").path]
    try! p.run()
    p.waitUntilExit()
    print(p.terminationStatus == 0 ? "icône (\(choix)) : \(dossier.path)/AppIcon.icns" : "iconutil a échoué")
}
