// Les visuels du Mac App Store (24/10) : 2880 × 1800 (16:10, le plus grand format accepté), en français.
// Les images de jeu viennent de la vitrine (Decoche --vitrine, Vitrine.swift) : un MacBook à encoche rendu à ×4 (ou ×6),
// qu'on recadre ici pour les gros plans. Une mise en page par visuel (plein cadre, gros plan, colonne, mosaïque,
// diptyque), le texte en Rubik (le logotype en est tiré), blanc, posé dans le ciel.
// Usage : swift outils/store.swift build/vitrine store/mac/fr
import AppKit
import CoreText

let args = CommandLine.arguments
let source = URL(fileURLWithPath: args.count > 1 ? args[1] : "build/vitrine")
let sortie = URL(fileURLWithPath: args.count > 2 ? args[2] : "store/mac/fr")
let W: CGFloat = 2880, H: CGFloat = 1800
let espace = CGColorSpace(name: CGColorSpace.sRGB)!

func police(_ nom: String, _ taille: CGFloat) -> NSFont {
    let url = URL(fileURLWithPath: "Ressources/polices/\(nom).ttf") as CFURL
    let d = (CTFontManagerCreateFontDescriptorsFromURL(url) as! [CTFontDescriptor])[0]
    return CTFontCreateWithFontDescriptor(d, taille, nil) as NSFont
}

func couleur(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func image(_ chemin: String) -> CGImage {
    let u = source.appendingPathComponent(chemin)
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else {
        fatalError("image introuvable : \(u.path)")
    }
    return i
}

/// Une région d'une image de la vitrine, en points de l'écran (1440 × 900, y vers le haut).
func region(_ i: CGImage, _ x: CGFloat, _ y: CGFloat, _ l: CGFloat, _ h: CGFloat) -> CGImage {
    let k = CGFloat(i.width) / 1440
    return i.cropping(to: CGRect(x: x * k, y: CGFloat(i.height) - (y + h) * k, width: l * k, height: h * k))!
}

func toile() -> CGContext {
    let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    return ctx
}

/// Le ciel de la marque (celui de l'icône, du haut vers le bas).
func ciel(_ ctx: CGContext, _ r: CGRect = CGRect(x: 0, y: 0, width: W, height: H)) {
    let g = CGGradient(colorsSpace: espace, colors: [couleur(0x1E2A6E), couleur(0x4B3F9E), couleur(0xA76BB8), couleur(0xE88FA0)] as CFArray,
                       locations: [0, 0.45, 0.82, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: r.maxY), end: CGPoint(x: 0, y: r.minY), options: [])
}

/// Du texte blanc ombré, dans un cadre (y vers le haut), aligné à gauche ou centré.
func texte(_ ctx: CGContext, _ s: String, _ r: CGRect, _ f: NSFont, centre: Bool = false, alpha: CGFloat = 1, interligne: CGFloat = 1.05) {
    let para = NSMutableParagraphStyle()
    para.alignment = centre ? .center : .left
    para.lineHeightMultiple = interligne
    let ombre = NSShadow()
    ombre.shadowColor = NSColor(white: 0, alpha: 0.35)
    ombre.shadowBlurRadius = 28
    ombre.shadowOffset = NSSize(width: 0, height: -4)
    let a = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: NSColor(white: 1, alpha: alpha),
                                                        .paragraphStyle: para, .shadow: ombre, .kern: f.pointSize * -0.01])
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    a.draw(with: r, options: [.usesLineFragmentOrigin])
    NSGraphicsContext.restoreGraphicsState()
}

/// La hauteur d'un texte sur cette largeur (mêmes réglages que `texte`).
func hauteur(_ s: String, _ f: NSFont, _ largeur: CGFloat, interligne: CGFloat = 1.05) -> CGFloat {
    let para = NSMutableParagraphStyle()
    para.lineHeightMultiple = interligne
    return ceil((s as NSString).boundingRect(with: CGSize(width: largeur, height: 4000), options: [.usesLineFragmentOrigin],
                                             attributes: [.font: f, .paragraphStyle: para, .kern: f.pointSize * -0.01]).height)
}

/// Un titre et sa phrase, l'un sous l'autre, à partir du haut du cadre.
func legende(_ ctx: CGContext, _ titre: String, _ phrase: String, x: CGFloat, haut: CGFloat, largeur: CGFloat, centre: Bool = false,
             corps: CGFloat = 132) {
    let ft = police("Rubik-Black", corps), fp = police("Rubik-Medium", corps * 0.42)
    let ht = hauteur(titre, ft, largeur)
    texte(ctx, titre, CGRect(x: x, y: haut - ht, width: largeur, height: ht), ft, centre: centre)
    guard !phrase.isEmpty else { return }
    let hp = hauteur(phrase, fp, largeur, interligne: 1.15)
    texte(ctx, phrase, CGRect(x: x, y: haut - ht - corps * 0.22 - hp, width: largeur, height: hp), fp, centre: centre, alpha: 0.88,
          interligne: 1.15)
}

/// Une image posée en carte : coins arrondis, ombre portée, un liseré clair.
func carte(_ ctx: CGContext, _ i: CGImage, _ r: CGRect, rayon: CGFloat = 44) {
    let forme = CGPath(roundedRect: r, cornerWidth: rayon, cornerHeight: rayon, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 60, color: couleur(0x0B0B10, 0.45))
    ctx.addPath(forme)
    ctx.setFillColor(couleur(0x0B0B10))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(forme)
    ctx.clip()
    ctx.draw(i, in: r)
    ctx.restoreGState()
    ctx.addPath(forme)
    ctx.setStrokeColor(couleur(0xFFFFFF, 0.25))
    ctx.setLineWidth(3)
    ctx.strokePath()
}

func ecrire(_ ctx: CGContext, _ nom: String) {
    let u = sortie.appendingPathComponent("\(nom).png")
    try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: u)
    print("store : \(u.path)")
}

// MARK: Les visuels
// Les sources : des instants choisis parmi des séries de vitrine (le robot joue au hasard, voir README), avec la région
// gardée, en points de l'écran.

/// 1. Plein cadre : ton bureau, le monstre sorti de l'encoche, le héros sur le Dock ; le logotype dans le ciel.
func monstre() {
    let ctx = toile()
    ctx.draw(image("x4/c17-39s.png"), in: CGRect(x: 0, y: 0, width: W, height: H))
    let logo = NSImage(contentsOf: URL(fileURLWithPath: "Ressources/marque/decoche-logo-couleur.png"))!
    let lw: CGFloat = 1320, lh = lw * logo.size.height / logo.size.width
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    logo.draw(in: NSRect(x: (W - lw) / 2, y: 1080, width: lw, height: lh))
    NSGraphicsContext.restoreGraphicsState()
    texte(ctx, "Le monstre de l'encoche se défend.", CGRect(x: 0, y: 930, width: W, height: 120), police("Rubik-Medium", 76), centre: true)
    ecrire(ctx, "01-monstre")
}

/// 2. Gros plan : le héros s'assemble, la tête du Finder, le corps tiré du Dock.
func heros() {
    let ctx = toile()
    ctx.draw(region(image("x4b/m-aube-1.2.png"), 400, 0, 480, 300), in: CGRect(x: 0, y: 0, width: W, height: H))
    legende(ctx, "Ton héros, c'est ton Mac.", "La tête du Finder, le corps fait des apps de ton Dock.", x: 150, haut: H - 150, largeur: 1250)
    ecrire(ctx, "02-heros")
}

/// 3. Colonne : de l'encoche au Dock, tes curseurs qui montent et qu'il te renvoie.
func curseurs() {
    let ctx = toile()
    ciel(ctx)
    let i = region(image("x4b/c-nuit-08-63s.png"), 520, 0, 600, 900)
    let h: CGFloat = 1640, l = h * CGFloat(i.width) / CGFloat(i.height)
    carte(ctx, i, CGRect(x: W - 150 - l, y: (H - h) / 2, width: l, height: h))
    legende(ctx, "Décoche tes curseurs.", "Il te les renvoie : rattrape-les au vol, ou cours les reprendre sur le Dock.",
            x: 150, haut: H - 420, largeur: W - l - 450)
    ecrire(ctx, "03-curseurs")
}

/// 4. Gros plan : la pluie d'apps, leurs ombres sur le Dock.
func apps() {
    let ctx = toile()
    ctx.draw(region(image("x4/c12-69s.png"), 250, 0, 720, 450), in: CGRect(x: 0, y: 0, width: W, height: H))
    legende(ctx, "Il te balance\ntes apps.", "Saute, esquive, casse-les au vol.", x: 150, haut: H - 150, largeur: 1150)
    ecrire(ctx, "04-apps")
}

/// 5. Mosaïque : quatre boosts de tes curseurs (sur cinq ; le viseur se voit mal en image), leur nom au-dessus.
func boosts() {
    let ctx = toile()
    ciel(ctx)
    legende(ctx, "Booste tes curseurs.", "", x: 0, haut: H - 80, largeur: W, centre: true, corps: 118)
    let noms = ["Curseur géant", "Copier-coller", "Roue multicolore", "Bazooka"]
    let sources = [region(image("x4b/b-geant-40.png"), 480, 60, 480, 300), region(image("x4b/b-copie-40.png"), 480, 560, 480, 300),
                   region(image("x4b/b-roue-22.png"), 560, 600, 480, 300), region(image("x4b/b-bazooka-40.png"), 496, 520, 480, 300)]
    let l: CGFloat = 960, h: CGFloat = l * 10 / 16, gx: CGFloat = 100, nom: CGFloat = 96
    let x0 = (W - 2 * l - gx) / 2, y0: CGFloat = 50
    for n in 0..<4 {
        let c = n % 2, r = 1 - n / 2
        let rect = CGRect(x: x0 + CGFloat(c) * (l + gx), y: y0 + CGFloat(r) * (h + nom + 34), width: l, height: h)
        carte(ctx, sources[n], rect, rayon: 36)
        texte(ctx, noms[n], CGRect(x: rect.minX + 6, y: rect.maxY + 14, width: l, height: 80), police("Rubik-Black", 58))
    }
    ecrire(ctx, "05-boosts")
}

/// 6. Diptyque : les deux fins.
func fins() {
    let ctx = toile()
    ctx.draw(region(image("x4b/d-dock-1.4.png"), 920, 0, 360, 450), in: CGRect(x: 0, y: 0, width: W / 2, height: H))
    ctx.draw(region(image("x4/v1.6.png"), 560, 0, 360, 450), in: CGRect(x: W / 2, y: 0, width: W / 2, height: H))
    ctx.setFillColor(couleur(0xFFFFFF, 0.9))
    ctx.fill(CGRect(x: W / 2 - 3, y: 0, width: 6, height: H))
    legende(ctx, "À la corbeille…", "Plus un membre : ta tête file à la Corbeille.", x: 120, haut: H - 130, largeur: W / 2 - 240, corps: 112)
    legende(ctx, "…ou encoche libérée.", "Il tombe de l'encoche et recrache tes apps.", x: W / 2 + 120, haut: H - 130, largeur: W / 2 - 240,
            corps: 112)
    ecrire(ctx, "06-fins")
}

try? FileManager.default.createDirectory(at: sortie, withIntermediateDirectories: true)
let quoi = args.count > 3 ? Set(args[3...]) : []
for (nom, f) in [("monstre", monstre), ("heros", heros), ("curseurs", curseurs), ("apps", apps), ("boosts", boosts), ("fins", fins)]
where quoi.isEmpty || quoi.contains(nom) {
    f()
}
