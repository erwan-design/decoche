// Les visuels du Mac App Store (24/10) : 2880 × 1800 (16:10, le plus grand format accepté), en français.
// Les images de jeu viennent de la vitrine (Decoche --vitrine, Vitrine.swift) : un MacBook à encoche rendu à ×4 (ou ×6),
// sur nos fonds neutres, qu'on recadre ici pour les gros plans.
// Direction (Erwan : le premier jet, au ciel de coucher de soleil, était « trop coloré » et ne mettait en avant ni l'OS,
// ni le héros, ni l'encoche) : c'est le Mac qui raconte le jeu. Chaque texte est porté par un élément de macOS, agrandi :
// une notification, la fenêtre d'informations du héros, Spotlight, une alerte, une fenêtre du Finder. La couleur ne vient
// que des apps (le héros, le Dock) ; le reste est le gris du système et le noir de l'encoche.
// Usage : swift outils/store.swift build/vitrine store/mac/fr [monstre heros curseurs apps boosts fins]
import AppKit
import CoreImage

let args = CommandLine.arguments
let source = URL(fileURLWithPath: args.count > 1 ? args[1] : "build/vitrine")
let sortie = URL(fileURLWithPath: args.count > 2 ? args[2] : "store/mac/fr")
let W: CGFloat = 2880, H: CGFloat = 1800
let espace = CGColorSpace(name: CGColorSpace.sRGB)!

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
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    return ctx
}

/// L'image, opaque (sans canal alpha : App Store Connect les refuse parfois).
func ecrire(_ ctx: CGContext, _ nom: String) {
    let opaque = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    opaque.draw(ctx.makeImage()!, in: CGRect(x: 0, y: 0, width: W, height: H))
    let u = sortie.appendingPathComponent("\(nom).png")
    try! NSBitmapImageRep(cgImage: opaque.makeImage()!).representation(using: .png, properties: [:])!.write(to: u)
    print("store : \(u.path)")
}

let icone = NSImage(contentsOfFile: "Ressources/icone-1024.png")!
let corbeille = NSImage(contentsOfFile: "/System/Library/CoreServices/Dock.app/Contents/Resources/s-trashempty@2x.png")!

/// L'icône d'une app du système (Safari est un lien : on le suit).
func appli(_ nom: String) -> NSImage {
    if nom == "Finder" { return NSWorkspace.shared.icon(forFile: "/System/Library/CoreServices/Finder.app") }
    let chemin = ["/System/Applications/\(nom).app", "/Applications/\(nom).app"].first { FileManager.default.fileExists(atPath: $0) }!
    return NSWorkspace.shared.icon(forFile: URL(fileURLWithPath: chemin).resolvingSymlinksInPath().path)
}

// MARK: Dessiner du macOS (en points du système, multipliés par `u`)

let encre = NSColor(white: 0.1, alpha: 1), secondaire = NSColor(white: 0.38, alpha: 1)

/// Le texte du système (SF Pro), dans un cadre (y vers le haut), à gauche, centré ou à droite.
func texte(_ ctx: CGContext, _ s: String, _ r: CGRect, taille: CGFloat, poids: NSFont.Weight = .regular, couleur c: NSColor = encre,
           alignement: NSTextAlignment = .left, interligne: CGFloat = 1.1) {
    let para = NSMutableParagraphStyle()
    para.alignment = alignement
    para.lineHeightMultiple = interligne
    let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: taille, weight: poids), .foregroundColor: c,
                                                        .paragraphStyle: para])
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    a.draw(with: r, options: [.usesLineFragmentOrigin])
    NSGraphicsContext.restoreGraphicsState()
}

func dessiner(_ ctx: CGContext, _ i: NSImage, _ r: CGRect) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    i.draw(in: r)
    NSGraphicsContext.restoreGraphicsState()
}

/// Un panneau de verre : l'image dessous floutée, un voile clair, un liseré, une ombre portée.
func verre(_ ctx: CGContext, _ r: CGRect, rayon: CGFloat, voile: CGFloat = 0.74) {
    let forme = CGPath(roundedRect: r, cornerWidth: rayon, cornerHeight: rayon, transform: nil)
    let dessous = ctx.makeImage()!
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -rayon * 0.45), blur: rayon * 1.5, color: CGColor(gray: 0, alpha: 0.24))
    ctx.addPath(forme)
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()
    let flou = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputImageKey: CIImage(cgImage: dessous).clampedToExtent(),
                                                           kCIInputRadiusKey: rayon * 1.1])!.outputImage!
    let net = CIContext().createCGImage(flou, from: CGRect(x: 0, y: 0, width: W, height: H))!
    ctx.saveGState()
    ctx.addPath(forme)
    ctx.clip()
    ctx.draw(net, in: CGRect(x: 0, y: 0, width: W, height: H))
    ctx.setFillColor(CGColor(gray: 0.985, alpha: voile))
    ctx.fill(r)
    ctx.restoreGState()
    ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 1.5, dy: 1.5), cornerWidth: rayon, cornerHeight: rayon, transform: nil))
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.75))
    ctx.setLineWidth(3)
    ctx.strokePath()
}

/// Un bouton en gélule : bleu (par défaut) ou gris.
func bouton(_ ctx: CGContext, _ titre: String, _ r: CGRect, defaut: Bool, u: CGFloat) {
    ctx.addPath(CGPath(roundedRect: r, cornerWidth: r.height / 2, cornerHeight: r.height / 2, transform: nil))
    ctx.setFillColor(defaut ? couleur(0x0A84FF) : CGColor(gray: 0, alpha: 0.09))
    ctx.fillPath()
    texte(ctx, titre, CGRect(x: r.minX, y: r.midY - 8.6 * u, width: r.width, height: 18 * u), taille: 13 * u, poids: .semibold,
          couleur: defaut ? .white : encre, alignement: .center)
}

/// Une notification : l'icône de Décoche, le titre, le texte, « maintenant ».
func notification(_ ctx: CGContext, titre: String, corps: String, droite: CGFloat, haut: CGFloat, u: CGFloat, largeur: CGFloat = 344) {
    let l = largeur * u, h = 84 * u
    let r = CGRect(x: droite - l, y: haut - h, width: l, height: h)
    verre(ctx, r, rayon: 24 * u)
    dessiner(ctx, icone, CGRect(x: r.minX + 10 * u, y: r.midY - 23 * u, width: 46 * u, height: 46 * u))
    let x = r.minX + 64 * u, lt = l - 64 * u - 16 * u
    texte(ctx, "maintenant", CGRect(x: x, y: r.maxY - 31 * u, width: lt, height: 16 * u), taille: 11 * u, couleur: secondaire,
          alignement: .right)
    texte(ctx, titre, CGRect(x: x, y: r.maxY - 33 * u, width: lt - 72 * u, height: 20 * u), taille: 13 * u, poids: .semibold)
    texte(ctx, corps, CGRect(x: x, y: r.minY + 8 * u, width: lt, height: 42 * u), taille: 13 * u, couleur: NSColor(white: 0.22, alpha: 1))
}

/// Une alerte : l'icône, le titre en gras, le message, deux boutons (le second par défaut).
func alerte(_ ctx: CGContext, titre: String, message: String, boutons: (String, String), centre: CGPoint, u: CGFloat) {
    let l = 272 * u, h = 232 * u
    let r = CGRect(x: centre.x - l / 2, y: centre.y - h / 2, width: l, height: h)
    verre(ctx, r, rayon: 26 * u, voile: 0.82)
    dessiner(ctx, icone, CGRect(x: r.midX - 33 * u, y: r.maxY - 84 * u, width: 66 * u, height: 66 * u))
    texte(ctx, titre, CGRect(x: r.minX + 18 * u, y: r.maxY - 136 * u, width: l - 36 * u, height: 44 * u), taille: 14 * u, poids: .bold,
          alignement: .center)
    texte(ctx, message, CGRect(x: r.minX + 18 * u, y: r.minY + 56 * u, width: l - 36 * u, height: 36 * u), taille: 12 * u,
          couleur: NSColor(white: 0.25, alpha: 1), alignement: .center)
    let lb = (l - 48 * u) / 2
    bouton(ctx, boutons.0, CGRect(x: r.minX + 18 * u, y: r.minY + 16 * u, width: lb, height: 30 * u), defaut: false, u: u)
    bouton(ctx, boutons.1, CGRect(x: r.minX + 30 * u + lb, y: r.minY + 16 * u, width: lb, height: 30 * u), defaut: true, u: u)
}

/// Une fenêtre (fond clair, barre de titre et ses trois feux) ; rend le cadre du contenu.
func fenetre(_ ctx: CGContext, _ r: CGRect, titre: String, u: CGFloat) -> CGRect {
    let forme = CGPath(roundedRect: r, cornerWidth: 18 * u, cornerHeight: 18 * u, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14 * u), blur: 44 * u, color: CGColor(gray: 0, alpha: 0.3))
    ctx.addPath(forme)
    ctx.setFillColor(couleur(0xF3F3F5))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 1, dy: 1), cornerWidth: 18 * u, cornerHeight: 18 * u, transform: nil))
    ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.12))
    ctx.setLineWidth(2)
    ctx.strokePath()
    let barre: CGFloat = 40 * u
    for (i, c) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
        ctx.setFillColor(couleur(UInt32(c)))
        ctx.fillEllipse(in: CGRect(x: r.minX + 16 * u + CGFloat(i) * 20 * u, y: r.maxY - barre / 2 - 6 * u, width: 12 * u, height: 12 * u))
    }
    texte(ctx, titre, CGRect(x: r.minX, y: r.maxY - barre / 2 - 9 * u, width: r.width, height: 18 * u), taille: 13 * u, poids: .semibold,
          alignement: .center)
    ctx.setFillColor(CGColor(gray: 0, alpha: 0.08))
    ctx.fill(CGRect(x: r.minX, y: r.maxY - barre, width: r.width, height: 2))
    return CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - barre)
}

func plein(_ ctx: CGContext, _ i: CGImage, _ r: CGRect = CGRect(x: 0, y: 0, width: W, height: H)) { ctx.draw(i, in: r) }

// MARK: Les visuels
// Les sources : des instants choisis parmi les séries de la vitrine (build/vitrine/neutre, et build/vitrine/v4 depuis les
// retouches du 24/10 : curseurs réduits, halo bleu des bonus, mort en gélatine ; le robot joue au hasard, voir le README),
// avec la région gardée, en points de l'écran.

/// 1. Plein cadre : ton bureau, l'encoche et son monstre, le héros sur le Dock ; le logotype ; une notification.
func monstre() {
    let ctx = toile()
    plein(ctx, image("v4/u-41.png"))
    let logo = NSImage(contentsOfFile: "Ressources/marque/decoche-logo-couleur.png")!
    let lw: CGFloat = 1300, lh = lw * logo.size.height / logo.size.width
    dessiner(ctx, logo, CGRect(x: (W - lw) / 2, y: 930, width: lw, height: lh))
    notification(ctx, titre: "Ton encoche cache un monstre.", corps: "Il se réveille sur ton vrai bureau, et il se défend.",
                 droite: W - 56, haut: H - 96, u: 3.2)
    ecrire(ctx, "01-monstre")
}

/// 2. Gros plan ×2 sur le héros qui s'assemble, et sa fenêtre d'informations, comme pour un fichier du Finder.
func heros() {
    let ctx = toile()
    plein(ctx, region(image("neutre/m-1.2.png"), 200, 0, 720, 450))
    let u: CGFloat = 3.9
    let r = CGRect(x: 120, y: H - 120 - 360 * u, width: 300 * u, height: 360 * u)
    let c = fenetre(ctx, r, titre: "Infos sur Héros", u: u)
    dessiner(ctx, appli("Finder"), CGRect(x: c.minX + 16 * u, y: c.maxY - 64 * u, width: 48 * u, height: 48 * u))
    texte(ctx, "Ton héros, c'est ton Mac.", CGRect(x: c.minX + 74 * u, y: c.maxY - 62 * u, width: 210 * u, height: 44 * u),
          taille: 16 * u, poids: .bold, interligne: 1.0)
    ctx.setFillColor(CGColor(gray: 0, alpha: 0.1))
    ctx.fill(CGRect(x: c.minX + 16 * u, y: c.maxY - 80 * u, width: c.width - 32 * u, height: 2))
    let lignes: [(String, String, [String])] = [("Tête :", "Finder", ["Finder"]), ("Torse :", "Safari", ["Safari"]),
                                                 ("Bras :", "Messages, Mail", ["Messages", "Mail"]),
                                                 ("Jambes :", "Plans, Photos", ["Maps", "Photos"]), ("Base :", "ton Dock", [])]
    var y = c.maxY - 112 * u
    for (cle, valeur, apps) in lignes {
        texte(ctx, cle, CGRect(x: c.minX, y: y, width: 88 * u, height: 20 * u), taille: 13 * u, poids: .medium, couleur: secondaire,
              alignement: .right)
        var x = c.minX + 98 * u
        for a in apps { dessiner(ctx, appli(a), CGRect(x: x, y: y + 0.5 * u, width: 19 * u, height: 19 * u)); x += 22 * u }
        texte(ctx, valeur, CGRect(x: x + 3 * u, y: y, width: c.maxX - x - 16 * u, height: 20 * u), taille: 13 * u)
        y -= 34 * u
    }
    texte(ctx, "La tête du Finder, le corps fait des apps de ton Dock : chaque Mac a son héros.",
          CGRect(x: c.minX + 16 * u, y: c.minY + 12 * u, width: c.width - 32 * u, height: 36 * u), taille: 12 * u, couleur: secondaire)
    ecrire(ctx, "02-heros")
}

/// 3. Le héros et ses curseurs, sur un bureau graphite ; Spotlight : « Décoche tes curseurs ».
func curseurs() {
    let ctx = toile()
    plein(ctx, region(image("v4/c-graph-55.png"), 360, 0, 720, 450))
    let u: CGFloat = 3.1
    let l = 560 * u, x = (W - l) / 2, haut = H - 140
    verre(ctx, CGRect(x: x, y: haut - 54 * u, width: l, height: 54 * u), rayon: 27 * u, voile: 0.84)
    let loupe = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)!
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 21 * u, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [secondaire])))!
    dessiner(ctx, loupe, CGRect(x: x + 18 * u, y: haut - 27 * u - loupe.size.height / 2, width: loupe.size.width, height: loupe.size.height))
    texte(ctx, "Décoche tes curseurs", CGRect(x: x + 54 * u, y: haut - 41 * u, width: l - 70 * u, height: 30 * u), taille: 22 * u)
    let resultats: [(NSImage, String)] = [(icone, "espace : lance un curseur vers l'encoche"),
                                          (appli("Finder"), "il te le renvoie : rattrape-le au vol"),
                                          (corbeille, "mains vides ? va le reprendre sur le Dock")]
    let rh: CGFloat = 42 * u
    let p = CGRect(x: x, y: haut - 66 * u - CGFloat(resultats.count) * rh - 16 * u, width: l, height: CGFloat(resultats.count) * rh + 16 * u)
    verre(ctx, p, rayon: 22 * u, voile: 0.84)
    for (i, (im, t)) in resultats.enumerated() {
        let ry = p.maxY - 8 * u - CGFloat(i + 1) * rh
        if i == 0 {
            ctx.addPath(CGPath(roundedRect: CGRect(x: p.minX + 8 * u, y: ry, width: l - 16 * u, height: rh), cornerWidth: 12 * u,
                               cornerHeight: 12 * u, transform: nil))
            ctx.setFillColor(couleur(0x0A84FF))
            ctx.fillPath()
        }
        dessiner(ctx, im, CGRect(x: p.minX + 18 * u, y: ry + 6 * u, width: 30 * u, height: 30 * u))
        texte(ctx, t, CGRect(x: p.minX + 58 * u, y: ry + 11 * u, width: l - 74 * u, height: 22 * u), taille: 15 * u,
              poids: i == 0 ? .semibold : .regular, couleur: i == 0 ? .white : encre)
    }
    ecrire(ctx, "03-curseurs")
}

/// 4. Gros plan sur la pluie d'apps et leurs ombres sur le Dock ; une alerte : « Le monstre veut te lancer 12 apps. »
func apps() {
    let ctx = toile()
    plein(ctx, region(image("v4/p-pluie-3.png"), 300, 0, 720, 450))
    alerte(ctx, titre: "Le monstre veut te lancer 12 apps.", message: "Saute, esquive, casse-les au vol.", boutons: ("Esquiver", "Sauter"),
           centre: CGPoint(x: W / 2 + 330, y: H - 520), u: 3.2)
    ecrire(ctx, "04-apps")
}

/// 5. Une fenêtre du Finder, « Booste tes curseurs » : quatre boosts en vignettes (le viseur à la place du copier-coller,
/// demande d'Erwan : « les curseurs reviennent à toi automatiquement sans devoir aller les chercher »).
func boosts() {
    let ctx = toile()
    plein(ctx, image("neutre/c-clair-01-21s.png"))
    let u: CGFloat = 2.6
    let r = CGRect(x: (W - 900 * u) / 2, y: 120, width: 900 * u, height: 600 * u)
    let c = fenetre(ctx, r, titre: "Booste tes curseurs", u: u)
    let items: [(String, String, CGImage)] = [
        ("Curseur géant", "trois fois plus fort", region(image("v4/b-geant-40.png"), 460, 600, 480, 300)),
        ("Viseur", "ils te reviennent seuls", region(image("v4/gv-24.png"), 324, 60, 480, 300)),
        ("Roue multicolore", "il rame 3 s", region(image("v4/b-roue-22.png"), 480, 600, 480, 300)),
        ("Bazooka", "5 coups et le souffle", region(image("v4/b-bazooka-58.png"), 500, 580, 480, 300))]
    let lv: CGFloat = 320 * u, hv: CGFloat = lv * 300 / 480, gx: CGFloat = 56 * u
    let x0 = c.midX - lv - gx / 2
    for (n, (nom, d, im)) in items.enumerated() {
        let col = CGFloat(n % 2), rang = CGFloat(1 - n / 2)
        let v = CGRect(x: x0 + col * (lv + gx), y: c.minY + 66 * u + rang * (hv + 74 * u), width: lv, height: hv)
        let forme = CGPath(roundedRect: v, cornerWidth: 10 * u, cornerHeight: 10 * u, transform: nil)
        ctx.saveGState(); ctx.addPath(forme); ctx.clip(); ctx.draw(im, in: v); ctx.restoreGState()
        ctx.addPath(forme); ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.12)); ctx.setLineWidth(2); ctx.strokePath()
        // le nom sous la vignette, comme dans le Finder (le deuxième, le viseur, est sélectionné)
        let t = 14 * u
        let lt = (nom as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: t, weight: .semibold)]).width + 20 * u
        let pastille = CGRect(x: v.midX - lt / 2, y: v.minY - 31 * u, width: lt, height: 24 * u)
        if n == 1 {
            ctx.addPath(CGPath(roundedRect: pastille, cornerWidth: 6 * u, cornerHeight: 6 * u, transform: nil))
            ctx.setFillColor(couleur(0x0A84FF)); ctx.fillPath()
        }
        texte(ctx, nom, CGRect(x: pastille.minX, y: pastille.minY + 2.5 * u, width: lt, height: 20 * u), taille: t, poids: .semibold,
              couleur: n == 1 ? .white : encre, alignement: .center)
        texte(ctx, d, CGRect(x: v.minX, y: v.minY - 54 * u, width: lv, height: 18 * u), taille: 12 * u, couleur: secondaire,
              alignement: .center)
    }
    ecrire(ctx, "05-boosts")
}

/// 6. Diptyque : la Corbeille (une alerte) et l'encoche libérée (une notification).
func fins() {
    let ctx = toile()
    plein(ctx, region(image("neutre/d-1.4.png"), 920, 0, 360, 450), CGRect(x: 0, y: 0, width: W / 2, height: H))
    plein(ctx, region(image("v4/ko-2.7.png"), 565, 0, 360, 450), CGRect(x: W / 2, y: 0, width: W / 2, height: H))
    ctx.setFillColor(CGColor(gray: 0, alpha: 0.85))
    ctx.fill(CGRect(x: W / 2 - 3, y: 0, width: 6, height: H))
    alerte(ctx, titre: "À la corbeille…", message: "Plus un membre : ta tête file à la Corbeille.", boutons: ("Fermer", "Rejouer"),
           centre: CGPoint(x: W / 4, y: H - 520), u: 3.2)
    notification(ctx, titre: "…ou encoche libérée.", corps: "Il tombe de l'encoche et recrache tes apps.", droite: W - 90, haut: H - 150,
                 u: 3.2, largeur: 380)
    ecrire(ctx, "06-fins")
}

try? FileManager.default.createDirectory(at: sortie, withIntermediateDirectories: true)
let quoi = args.count > 3 ? Set(args[3...]) : []
for (nom, f) in [("monstre", monstre), ("heros", heros), ("curseurs", curseurs), ("apps", apps), ("boosts", boosts), ("fins", fins)]
where quoi.isEmpty || quoi.contains(nom) {
    f()
}
