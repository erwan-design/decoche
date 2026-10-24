// Les fonds d'écran de Décoche, dessinés en code, pour les visuels du store (24/10) : sur une image publique, pas
// d'Aerial ni de fond d'Apple (leurs droits), mais des collines au ciel de l'icône. Trois heures : crépuscule (l'icône
// elle-même), nuit, aube (le jour vert rappelait trop « Bliss » de Windows XP). Le haut reste calme, c'est là que le monstre sort de l'encoche.
// Usage : swift outils/fonds.swift build/vitrine/fonds [largeur hauteur]   (5760 × 3600 par défaut : le ×4 d'un MacBook)
import AppKit

let args = CommandLine.arguments
let dossier = URL(fileURLWithPath: args.count > 1 ? args[1] : "build/vitrine/fonds")
let W = args.count > 3 ? CGFloat(Double(args[2])!) : 5760
let H = args.count > 3 ? CGFloat(Double(args[3])!) : 3600
let espace = CGColorSpace(name: CGColorSpace.sRGB)!

func couleur(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

struct Colline {
    /// hauteur moyenne (fraction de H), ondulations (amplitude en fraction de H, fréquence en tours sur la largeur, phase)
    let base: CGFloat
    let ondes: [(CGFloat, CGFloat, CGFloat)]
    let haut: UInt32, bas: UInt32
}

struct Fond {
    let nom: String
    let ciel: [UInt32]
    let lieux: [CGFloat]
    let astre: (x: CGFloat, y: CGFloat, r: CGFloat, c: UInt32)?
    let etoiles: Bool
    let collines: [Colline]
}

let fonds: [Fond] = [
    Fond(nom: "crepuscule", ciel: [0x1E2A6E, 0x4B3F9E, 0xA76BB8, 0xE88FA0, 0xFFC07A], lieux: [0, 0.32, 0.6, 0.8, 1],
         astre: (0.27, 0.36, 0.05, 0xFFE2A8), etoiles: false,
         collines: [Colline(base: 0.40, ondes: [(0.035, 1.3, 0.4), (0.015, 3.1, 1.9)], haut: 0xC97FA6, bas: 0xA96BA0),
                    Colline(base: 0.31, ondes: [(0.045, 0.9, 2.2), (0.02, 2.4, 0.3)], haut: 0x8A5C9E, bas: 0x6E4B92),
                    Colline(base: 0.21, ondes: [(0.05, 1.1, 4.0), (0.018, 2.9, 1.1)], haut: 0x4E3C86, bas: 0x3A2F72),
                    Colline(base: 0.11, ondes: [(0.04, 0.7, 0.9), (0.02, 2.2, 3.3)], haut: 0x2A2563, bas: 0x1B1A49)]),
    Fond(nom: "nuit", ciel: [0x070A22, 0x10184A, 0x23358F, 0x4B4FA8], lieux: [0, 0.4, 0.82, 1],
         astre: (0.76, 0.62, 0.035, 0xF4F1FF), etoiles: true,
         collines: [Colline(base: 0.38, ondes: [(0.03, 1.2, 1.4), (0.015, 3.3, 0.2)], haut: 0x3A3C8E, bas: 0x2E3078),
                    Colline(base: 0.29, ondes: [(0.045, 0.8, 0.6), (0.02, 2.6, 2.8)], haut: 0x262A6B, bas: 0x1E215A),
                    Colline(base: 0.19, ondes: [(0.05, 1.0, 3.1), (0.018, 3.0, 0.5)], haut: 0x171B4A, bas: 0x11143A),
                    Colline(base: 0.10, ondes: [(0.04, 0.75, 2.0), (0.02, 2.3, 1.2)], haut: 0x0C0F2E, bas: 0x080A22)]),
    Fond(nom: "aube", ciel: [0x5C8FE0, 0x9DB8F0, 0xD9C4E8, 0xFFD9B8], lieux: [0, 0.4, 0.78, 1],
         astre: (0.72, 0.42, 0.04, 0xFFF3DA), etoiles: false,
         collines: [Colline(base: 0.39, ondes: [(0.03, 1.25, 2.6), (0.014, 3.2, 0.7)], haut: 0xA9DCD6, bas: 0x93CFCB),
                    Colline(base: 0.30, ondes: [(0.045, 0.85, 1.3), (0.02, 2.5, 2.1)], haut: 0x6FB9BA, bas: 0x5AA8AD),
                    Colline(base: 0.20, ondes: [(0.05, 1.05, 4.4), (0.018, 2.8, 0.4)], haut: 0x3E8E9B, bas: 0x327C8C),
                    Colline(base: 0.10, ondes: [(0.04, 0.7, 0.2), (0.02, 2.1, 2.5)], haut: 0x25607A, bas: 0x1B4A63)]),
]

func dessiner(_ f: Fond) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: espace,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    // le ciel
    let g = CGGradient(colorsSpace: espace, colors: f.ciel.map { couleur($0) } as CFArray, locations: f.lieux)!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: H * 0.3), options: [.drawsAfterEndLocation])
    if f.etoiles {
        var gen = SystemRandomNumberGenerator()
        for _ in 0..<420 {
            let x = CGFloat.random(in: 0...W, using: &gen), y = CGFloat.random(in: H * 0.35...H, using: &gen)
            let r = CGFloat.random(in: 0.6...2.2, using: &gen) * W / 2880
            ctx.setFillColor(couleur(0xFFFFFF, CGFloat.random(in: 0.25...0.85, using: &gen) * (y - H * 0.35) / (H * 0.65)))
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
    }
    if let a = f.astre {
        let c = CGPoint(x: a.x * W, y: a.y * H), r = a.r * W
        let halo = CGGradient(colorsSpace: espace, colors: [couleur(a.c, f.etoiles ? 0.35 : 0.55), couleur(a.c, 0)] as CFArray,
                              locations: [0, 1])!
        ctx.drawRadialGradient(halo, startCenter: c, startRadius: r * 0.8, endCenter: c, endRadius: r * (f.etoiles ? 3.5 : 6), options: [])
        ctx.setFillColor(couleur(a.c))
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }
    // les collines, de la plus lointaine à la plus proche
    for c in f.collines {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 0))
        let pas = W / 240
        var x: CGFloat = 0
        var sommet: CGFloat = 0
        while x <= W + pas {
            var y = c.base * H
            for (a, fr, ph) in c.ondes { y += a * H * sin(x / W * fr * 2 * .pi + ph) }
            sommet = max(sommet, y)
            p.addLine(to: CGPoint(x: x, y: y))
            x += pas
        }
        p.addLine(to: CGPoint(x: W, y: 0))
        p.closeSubpath()
        ctx.saveGState()
        ctx.addPath(p)
        ctx.clip()
        let d = CGGradient(colorsSpace: espace, colors: [couleur(c.haut), couleur(c.bas)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(d, start: CGPoint(x: 0, y: sommet), end: CGPoint(x: 0, y: 0), options: [])
        ctx.restoreGState()
    }
    return ctx.makeImage()!
}

try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
for f in fonds {
    let image = dessiner(f)
    let url = dossier.appendingPathComponent("\(f.nom).png")
    try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: url)
    print("fond : \(url.path)")
}
