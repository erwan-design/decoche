// L'icône de GULP · Bureau, dessinée en code : un bureau au coucher du soleil, le monstre noir qui pend de l'encoche
// (ses yeux, sa petite bouche rouge), et le héros (Erwan : « j'aurais mis aussi le perso ») debout sur le Dock, qui
// lui lance un curseur. Sa tête est une tuile à nous, pas le visage du Finder (une marque d'Apple) ; son corps, des
// tuiles d'apps, comme en jeu.
// Usage : swift outils/icone.swift Ressources   →   Ressources/icone-1024.png et Ressources/AppIcon.icns
import AppKit

let dossier = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Ressources")
let S: CGFloat = 1024
let espace = CGColorSpace(name: CGColorSpace.sRGB)!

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

func dessiner() -> CGImage {
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let cadre = CGRect(x: 100, y: 100, width: 824, height: 824)
    let forme = squircle(cadre)
    // l'ombre portée de l'icône
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: couleur(0x000000, 0.35))
    ctx.addPath(forme)
    ctx.setFillColor(couleur(0x2B3F9E))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(forme)
    ctx.clip()
    // le bureau : un ciel de fin de journée
    let ciel = CGGradient(colorsSpace: espace, colors: [couleur(0xFFB86B), couleur(0xE77FA6), couleur(0x6B5BC4), couleur(0x23358F)] as CFArray,
                          locations: [0, 0.38, 0.68, 1])!
    ctx.drawLinearGradient(ciel, start: CGPoint(x: 0, y: cadre.maxY), end: CGPoint(x: 0, y: cadre.minY), options: [])
    // deux collines au loin
    for (h, c) in [(CGFloat(330), couleur(0x3A3C8E, 0.55)), (CGFloat(250), couleur(0x1E2A6E, 0.7))] {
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

    // le monstre : il pend de l'encoche, en haut au milieu
    let haut = cadre.maxY + 10
    let cx = S / 2
    let demiEncoche: CGFloat = 140, demiTete: CGFloat = 190, bas: CGFloat = 640
    let m = CGMutablePath()
    m.move(to: CGPoint(x: cx - demiEncoche, y: haut))
    m.addCurve(to: CGPoint(x: cx - demiTete, y: (haut + bas) / 2 - 10),
               control1: CGPoint(x: cx - demiEncoche, y: haut - 50), control2: CGPoint(x: cx - demiTete, y: haut - 60))
    m.addCurve(to: CGPoint(x: cx, y: bas),
               control1: CGPoint(x: cx - demiTete, y: bas + 36), control2: CGPoint(x: cx - demiTete * 0.55, y: bas))
    m.addCurve(to: CGPoint(x: cx + demiTete, y: (haut + bas) / 2 - 10),
               control1: CGPoint(x: cx + demiTete * 0.55, y: bas), control2: CGPoint(x: cx + demiTete, y: bas + 36))
    m.addCurve(to: CGPoint(x: cx + demiEncoche, y: haut),
               control1: CGPoint(x: cx + demiTete, y: haut - 60), control2: CGPoint(x: cx + demiEncoche, y: haut - 50))
    m.closeSubpath()
    ctx.addPath(m)
    ctx.setFillColor(couleur(0x000000))
    ctx.fillPath()
    // ses yeux, qui regardent le curseur qui arrive ; sa petite bouche rouge
    for s: CGFloat in [-1, 1] {
        let o = CGPoint(x: cx + s * 76, y: 744)
        ctx.setFillColor(couleur(0xFFFFFF))
        ctx.fillEllipse(in: CGRect(x: o.x - 34, y: o.y - 34, width: 68, height: 68))
        ctx.setFillColor(couleur(0x000000))
        ctx.fillEllipse(in: CGRect(x: o.x - 16 + 9, y: o.y - 16 - 12, width: 32, height: 32))
    }
    ctx.setFillColor(couleur(0xFF4D3D))
    ctx.fillEllipse(in: CGRect(x: cx - 27, y: 668, width: 54, height: 20))

    // le Dock, en bas : du verre et quelques apps
    let dock = CGRect(x: 230, y: 150, width: 564, height: 96)
    ctx.addPath(CGPath(roundedRect: dock, cornerWidth: 30, cornerHeight: 30, transform: nil))
    ctx.setFillColor(couleur(0xFFFFFF, 0.32))
    ctx.fillPath()
    for (i, c) in [0x34C759, 0xFF9F0A, 0x0A84FF, 0xFF375F, 0xBF5AF2].enumerated() {
        let r = CGRect(x: dock.minX + 26 + CGFloat(i) * 106, y: dock.minY + 16, width: 64, height: 64)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 16, cornerHeight: 16, transform: nil))
        ctx.setFillColor(couleur(UInt32(c)))
        ctx.fillPath()
    }

    // le héros, debout sur le Dock : des tuiles d'apps, une ombre douce sous chacune
    func tuile(_ r: CGRect, _ c: CGColor, _ angle: CGFloat = 0) {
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
    let hx: CGFloat = 470, pied = dock.maxY + 2
    tuile(CGRect(x: hx - 66, y: pied, width: 58, height: 58), couleur(0xFF375F), 0.08)
    tuile(CGRect(x: hx + 8, y: pied, width: 58, height: 58), couleur(0xBF5AF2), -0.08)
    tuile(CGRect(x: hx - 112, y: pied + 92, width: 56, height: 56), couleur(0x34C759), -0.35)
    // le torse : une tuile claire, ses petites apps en grille
    let torse = CGRect(x: hx - 58, y: pied + 52, width: 116, height: 106)
    tuile(torse, couleur(0xF2F2F7))
    let points = [0xFF3B30, 0xFF9F0A, 0x34C759, 0x0A84FF, 0xBF5AF2, 0xFF375F, 0x5AC8FA, 0xFFD60A, 0x30D158]
    for (i, c) in points.enumerated() {
        let x = torse.minX + 24 + CGFloat(i % 3) * 30, y = torse.maxY - 32 - CGFloat(i / 3) * 28
        ctx.setFillColor(couleur(UInt32(c)))
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: 18, height: 18), cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.fillPath()
    }
    // le bras qui lance, levé vers le curseur
    tuile(CGRect(x: hx + 66, y: pied + 196, width: 56, height: 56), couleur(0xFF9F0A), 0.5)
    // la tête : une tuile bleue qui sourit, les yeux levés vers le monstre
    let tete = CGRect(x: hx - 74, y: pied + 150, width: 148, height: 148)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: couleur(0x000000, 0.35))
    let crane = CGPath(roundedRect: tete, cornerWidth: 38, cornerHeight: 38, transform: nil)
    ctx.addPath(crane)
    ctx.setFillColor(couleur(0x1E6FD9))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(crane)
    ctx.clip()
    let bleu = CGGradient(colorsSpace: espace, colors: [couleur(0x6CC4FF), couleur(0x1E6FD9)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bleu, start: CGPoint(x: 0, y: tete.maxY), end: CGPoint(x: 0, y: tete.minY), options: [])
    ctx.restoreGState()
    ctx.setFillColor(couleur(0x0B2447))
    for dx: CGFloat in [-30, 30] {
        ctx.fillEllipse(in: CGRect(x: tete.midX + dx - 11 + 4, y: tete.midY + 14, width: 22, height: 32))
    }
    ctx.setStrokeColor(couleur(0x0B2447))
    ctx.setLineWidth(9)
    ctx.setLineCap(.round)
    ctx.addArc(center: CGPoint(x: tete.midX, y: tete.midY - 6), radius: 36, startAngle: .pi * 1.18, endAngle: .pi * 1.82, clockwise: false)
    ctx.strokePath()

    // le curseur qui part de sa main vers le monstre, avec sa traînée
    ctx.setStrokeColor(couleur(0xFFFFFF, 0.6))
    ctx.setLineWidth(10)
    for k: CGFloat in [0, 1, 2] {
        let a = CGPoint(x: 612 + k * 20, y: 524 - k * 6)
        ctx.move(to: a)
        ctx.addLine(to: CGPoint(x: a.x + 22, y: a.y - 36))
        ctx.strokePath()
    }
    ctx.saveGState()
    ctx.translateBy(x: 588, y: 642)
    ctx.scaleBy(x: 8.5, y: -8.5)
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

    // un léger reflet en haut, comme le verre des icônes du Mac
    let reflet = CGGradient(colorsSpace: espace, colors: [couleur(0xFFFFFF, 0.22), couleur(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(reflet, start: CGPoint(x: 0, y: cadre.maxY), end: CGPoint(x: 0, y: cadre.midY + 120), options: [])
    ctx.restoreGState()
    // le bord, à peine
    ctx.addPath(forme)
    ctx.setStrokeColor(couleur(0xFFFFFF, 0.18))
    ctx.setLineWidth(3)
    ctx.strokePath()
    return ctx.makeImage()!
}

func ecrire(_ image: CGImage, _ cote: Int, _ url: URL) {
    let ctx = CGContext(data: nil, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: cote, height: cote))
    try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: url)
}

let image = dessiner()
try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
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
print(p.terminationStatus == 0 ? "icône : \(dossier.path)/AppIcon.icns" : "iconutil a échoué")
