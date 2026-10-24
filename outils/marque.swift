// Le logotype de Décoche, dessiné en code (24/10), en SVG (vecteurs, pour Figma) et en PNG.
// Les lettres sont en Rubik Black (licence OFL, Ressources/polices), traitées comme le curseur du Mac : noires, bordées
// de blanc. Le O, au centre du mot, est le monstre de l'encoche (noir, deux yeux, le nez rouge) ; l'accent du É est un
// vrai curseur, tourné comme une flèche qu'on décoche. Trois versions : couleur, noir, blanc (ces deux-là sans bord, les
// yeux évidés).
// Usage : swift outils/marque.swift Ressources/marque
import AppKit
import CoreText

let dossier = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Ressources/marque")
let police: CTFont = {
    let url = URL(fileURLWithPath: "Ressources/polices/Rubik-Black.ttf") as CFURL
    let d = (CTFontManagerCreateFontDescriptorsFromURL(url) as! [CTFontDescriptor])[0]
    return CTFontCreateWithFontDescriptor(d, 200, nil)
}()

// MARK: Les formes (repère y vers le haut, la ligne de base à 0)

/// Les lettres de DECOCHE, avec leur crénage, un peu espacées ; le O à part (c'est le monstre).
func lettres() -> (lettres: [CGPath], o: CGPath, e: CGRect) {
    let texte = "DECOCHE" as CFString
    let attr = CFAttributedStringCreate(nil, texte, [kCTFontAttributeName: police, kCTKernAttributeName: 6] as CFDictionary)!
    let ligne = CTLineCreateWithAttributedString(attr)
    let run = (CTLineGetGlyphRuns(ligne) as! [CTRun])[0]
    let n = CTRunGetGlyphCount(run)
    var glyphes = [CGGlyph](repeating: 0, count: n), positions = [CGPoint](repeating: .zero, count: n)
    CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphes)
    CTRunGetPositions(run, CFRange(location: 0, length: n), &positions)
    var res: [CGPath] = [], o = CGMutablePath() as CGPath, e = CGRect.zero
    for i in 0..<n {
        var t = CGAffineTransform(translationX: positions[i].x, y: positions[i].y)
        let p = CTFontCreatePathForGlyph(police, glyphes[i], &t)!
        if i == 3 { o = p } else { res.append(p) }
        if i == 1 { e = p.boundingBoxOfPath }
    }
    return (res, o, e)
}

/// Le O plein : on ne garde que son contour extérieur.
func plein(_ p: CGPath) -> CGPath {
    var contours: [CGMutablePath] = []
    p.applyWithBlock { e in
        let el = e.pointee
        switch el.type {
        case .moveToPoint: let c = CGMutablePath(); c.move(to: el.points[0]); contours.append(c)
        case .addLineToPoint: contours.last?.addLine(to: el.points[0])
        case .addQuadCurveToPoint: contours.last?.addQuadCurve(to: el.points[1], control: el.points[0])
        case .addCurveToPoint: contours.last?.addCurve(to: el.points[2], control1: el.points[0], control2: el.points[1])
        case .closeSubpath: contours.last?.closeSubpath()
        @unknown default: break
        }
    }
    return contours.max { $0.boundingBoxOfPath.width < $1.boundingBoxOfPath.width }!
}

/// Le pointeur du Mac (les points du jeu, Jeu.swift), la pointe en `pointe`, tourné de `angle` (radians, sens horaire).
func curseur(pointe: CGPoint, hauteur: CGFloat, angle: CGFloat) -> CGPath {
    let points: [CGPoint] = [CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 17), CGPoint(x: 4.6, y: 13.6), CGPoint(x: 7.2, y: 19.6),
                             CGPoint(x: 9.6, y: 18.6), CGPoint(x: 7, y: 12.8), CGPoint(x: 12, y: 12.8)]
    let e = hauteur / 18.6
    let t = CGAffineTransform(translationX: pointe.x, y: pointe.y).rotated(by: -angle).scaledBy(x: e, y: -e)
        .translatedBy(x: -1, y: -1)
    let p = CGMutablePath()
    p.addLines(between: points, transform: t)
    p.closeSubpath()
    return p
}

struct Logo {
    let lettres: [CGPath]
    let o: CGPath
    let accent: CGPath
    let yeux: [(CGPoint, CGFloat)]      // le blanc des yeux
    let pupilles: [(CGPoint, CGFloat)]
    let nez: CGRect
    let cadre: CGRect
}

func logo() -> Logo {
    let (l, o0, e) = lettres()
    let o = plein(o0)
    let b = o.boundingBoxOfPath
    // les yeux, comme ceux de l'icône : grands, ronds, qui regardent la flèche (en haut à gauche)
    let r = b.width * 0.15
    let yeux = [CGPoint(x: b.midX - b.width * 0.2, y: b.midY + b.height * 0.07), CGPoint(x: b.midX + b.width * 0.2, y: b.midY + b.height * 0.07)]
    let pupilles = yeux.map { (CGPoint(x: $0.x - r * 0.3, y: $0.y + r * 0.25), r * 0.5) }
    let nez = CGRect(x: b.midX - b.width * 0.1, y: b.midY - b.height * 0.2, width: b.width * 0.2, height: b.height * 0.085)
    // l'accent : un curseur qui file en haut à droite, au-dessus du E
    let h = e.height * 0.52
    let accent = curseur(pointe: CGPoint(x: e.midX + e.width * 0.36, y: e.maxY + h * 1.08), hauteur: h, angle: 0.95)
    var cadre = l.reduce(b) { $0.union($1.boundingBoxOfPath) }.union(accent.boundingBoxOfPath)
    cadre = cadre.insetBy(dx: -16, dy: -16)
    return Logo(lettres: l, o: o, accent: accent, yeux: yeux.map { ($0, r) }, pupilles: pupilles, nez: nez, cadre: cadre)
}

// MARK: SVG

func svgChemin(_ p: CGPath, _ h: CGFloat, _ ox: CGFloat, _ oy: CGFloat) -> String {
    var s = ""
    func pt(_ q: CGPoint) -> String { String(format: "%.2f %.2f", q.x - ox, h - (q.y - oy)) }
    p.applyWithBlock { e in
        let el = e.pointee
        switch el.type {
        case .moveToPoint: s += "M\(pt(el.points[0]))"
        case .addLineToPoint: s += "L\(pt(el.points[0]))"
        case .addQuadCurveToPoint: s += "Q\(pt(el.points[0])) \(pt(el.points[1]))"
        case .addCurveToPoint: s += "C\(pt(el.points[0])) \(pt(el.points[1])) \(pt(el.points[2]))"
        case .closeSubpath: s += "Z"
        @unknown default: break
        }
    }
    return s
}

func cercle(_ c: CGPoint, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil) }

enum Version: String { case couleur, noir, blanc }

func svg(_ L: Logo, _ v: Version) -> String {
    let c = L.cadre, h = c.height
    func d(_ p: CGPath) -> String { svgChemin(p, h, c.minX, c.minY) }
    let formes = L.lettres + [L.accent]
    var s = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(Int(c.width))\" height=\"\(Int(h))\" viewBox=\"0 0 \(Int(c.width)) \(Int(h))\">\n"
    switch v {
    case .couleur:
        // le bord blanc (un trait épais sous les lettres), puis le noir
        let tout = (formes + [L.o]).map(d).joined()
        s += "  <path id=\"bord\" d=\"\(tout)\" fill=\"#FFFFFF\" stroke=\"#FFFFFF\" stroke-width=\"16\" stroke-linejoin=\"round\"/>\n"
        s += "  <path id=\"lettres\" d=\"\(formes.map(d).joined())\" fill=\"#0B0B10\"/>\n"
        s += "  <path id=\"monstre\" d=\"\(d(L.o))\" fill=\"#0B0B10\"/>\n"
        s += "  <path id=\"yeux\" d=\"\(L.yeux.map { d(cercle($0.0, $0.1)) }.joined())\" fill=\"#FFFFFF\"/>\n"
        s += "  <path id=\"pupilles\" d=\"\(L.pupilles.map { d(cercle($0.0, $0.1)) }.joined())\" fill=\"#0B0B10\"/>\n"
        s += "  <path id=\"nez\" d=\"\(d(CGPath(ellipseIn: L.nez, transform: nil)))\" fill=\"#FF5A4A\"/>\n"
    case .noir, .blanc:
        let encre = v == .noir ? "#0B0B10" : "#FFFFFF"
        // les yeux évidés (règle pair-impair), les pupilles par-dessus
        let o = d(L.o) + L.yeux.map { d(cercle($0.0, $0.1)) }.joined()
        s += "  <path id=\"lettres\" d=\"\(formes.map(d).joined())\" fill=\"\(encre)\"/>\n"
        s += "  <path id=\"monstre\" d=\"\(o)\" fill=\"\(encre)\" fill-rule=\"evenodd\"/>\n"
        s += "  <path id=\"pupilles\" d=\"\(L.pupilles.map { d(cercle($0.0, $0.1)) }.joined())\" fill=\"\(encre)\"/>\n"
    }
    return s + "</svg>\n"
}

// MARK: PNG

func png(_ L: Logo, _ v: Version, echelle k: CGFloat, ombre: Bool) -> CGImage {
    let c = L.cadre
    let ctx = CGContext(data: nil, width: Int(c.width * k), height: Int(c.height * k), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: k, y: k)
    ctx.translateBy(x: -c.minX, y: -c.minY)
    let encre = CGColor(srgbRed: 11 / 255, green: 11 / 255, blue: 16 / 255, alpha: 1)
    let blanc = CGColor(gray: 1, alpha: 1)
    let formes = L.lettres + [L.accent]
    if v == .couleur {
        ctx.saveGState()
        if ombre { ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: CGColor(gray: 0, alpha: 0.35)) }
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        for p in formes + [L.o] { ctx.addPath(p) }
        ctx.setLineWidth(16)
        ctx.setLineJoin(.round)
        ctx.setStrokeColor(blanc)
        ctx.setFillColor(blanc)
        ctx.drawPath(using: .fillStroke)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
        for p in formes + [L.o] { ctx.addPath(p) }
        ctx.setFillColor(encre)
        ctx.fillPath()
        for (p, r) in L.yeux { ctx.addPath(cercle(p, r)) }
        ctx.setFillColor(blanc)
        ctx.fillPath()
        for (p, r) in L.pupilles { ctx.addPath(cercle(p, r)) }
        ctx.setFillColor(encre)
        ctx.fillPath()
        ctx.setFillColor(CGColor(srgbRed: 1, green: 0.353, blue: 0.29, alpha: 1))
        ctx.fillEllipse(in: L.nez)
    } else {
        let couleur = v == .noir ? encre : blanc
        for p in formes { ctx.addPath(p) }
        ctx.setFillColor(couleur)
        ctx.fillPath()
        ctx.addPath(L.o)
        for (p, r) in L.yeux { ctx.addPath(cercle(p, r)) }
        ctx.fillPath(using: .evenOdd)
        for (p, r) in L.pupilles { ctx.addPath(cercle(p, r)) }
        ctx.fillPath()
    }
    return ctx.makeImage()!
}

try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
let L = logo()
for v in [Version.couleur, .noir, .blanc] {
    try! svg(L, v).write(to: dossier.appendingPathComponent("decoche-logo-\(v.rawValue).svg"), atomically: true, encoding: .utf8)
    let image = png(L, v, echelle: 2, ombre: v == .couleur)
    try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        .write(to: dossier.appendingPathComponent("decoche-logo-\(v.rawValue).png"))
}
print("logotype : \(dossier.path) (\(Int(L.cadre.width)) × \(Int(L.cadre.height)) pt)")
