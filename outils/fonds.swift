// Les fonds d'écran de Décoche, dessinés en code, pour les visuels du store (24/10) : sur une image publique, pas
// d'Aerial ni de fond d'Apple (leurs droits). Neutres, comme un bureau de Mac (Erwan : le crépuscule de l'icône était
// « trop coloré », il ne mettait pas en avant l'OS, le héros, l'encoche) : la couleur ne vient que des apps. Deux : clair
// (l'encoche noire y tranche) et graphite. Le haut reste calme, c'est là que le monstre sort de l'encoche.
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
    Fond(nom: "clair", ciel: [0xCBD3DE, 0xDDE2EA, 0xEDEFF3, 0xF6F6F8], lieux: [0, 0.4, 0.8, 1],
         astre: nil, etoiles: false,
         collines: [Colline(base: 0.40, ondes: [(0.035, 1.3, 0.4), (0.015, 3.1, 1.9)], haut: 0xD5DAE2, bas: 0xC8CED8),
                    Colline(base: 0.31, ondes: [(0.045, 0.9, 2.2), (0.02, 2.4, 0.3)], haut: 0xB8C0CC, bas: 0xA9B2C0),
                    Colline(base: 0.21, ondes: [(0.05, 1.1, 4.0), (0.018, 2.9, 1.1)], haut: 0x97A1B1, bas: 0x8994A5),
                    Colline(base: 0.11, ondes: [(0.04, 0.7, 0.9), (0.02, 2.2, 3.3)], haut: 0x768194, bas: 0x667186)]),
    Fond(nom: "graphite", ciel: [0x101114, 0x1A1C21, 0x262930, 0x30333B], lieux: [0, 0.45, 0.85, 1],
         astre: nil, etoiles: false,
         collines: [Colline(base: 0.38, ondes: [(0.03, 1.2, 1.4), (0.015, 3.3, 0.2)], haut: 0x3A3E47, bas: 0x33363E),
                    Colline(base: 0.29, ondes: [(0.045, 0.8, 0.6), (0.02, 2.6, 2.8)], haut: 0x2C2F36, bas: 0x26282E),
                    Colline(base: 0.19, ondes: [(0.05, 1.0, 3.1), (0.018, 3.0, 0.5)], haut: 0x202227, bas: 0x1B1D21),
                    Colline(base: 0.10, ondes: [(0.04, 0.75, 2.0), (0.02, 2.3, 1.2)], haut: 0x15161A, bas: 0x101114)]),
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
