import AppKit

/// Les vraies fenêtres ouvertes à l'écran : le terrain de Bouchon. Leurs positions se lisent sans autorisation
/// (CGWindowList donne le cadre de chaque fenêtre ; seul leur titre demanderait l'enregistrement de l'écran).
struct Fenetre: Equatable {
    let id: Int
    /// Dans les coordonnées du jeu : origine en bas à gauche de l'écran principal, en points.
    let cadre: CGRect
}

enum Fenetres {
    /// Les fenêtres normales visibles sur cet écran, de la plus en avant à la plus en arrière (hors les nôtres).
    static func lire(_ ecran: NSScreen) -> [Fenetre] {
        guard let liste = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return [] }
        let moi = Int(ProcessInfo.processInfo.processIdentifier)
        // CGWindowList compte depuis le haut de l'écran principal ; le jeu, depuis le bas
        let hautPrincipal = NSScreen.screens.first?.frame.maxY ?? ecran.frame.maxY
        var res: [Fenetre] = []
        for w in liste {
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  (w[kCGWindowOwnerPID as String] as? Int) != moi,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
                  let b = w[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: b as CFDictionary),
                  rect.width > 60, rect.height > 40,
                  let id = w[kCGWindowNumber as String] as? Int else { continue }
            let enBas = CGRect(x: rect.minX, y: hautPrincipal - rect.maxY, width: rect.width, height: rect.height)
            guard enBas.intersects(ecran.frame) else { continue }
            let local = enBas.offsetBy(dx: -ecran.frame.minX, dy: -ecran.frame.minY)
            res.append(Fenetre(id: id, cadre: local))
        }
        return res
    }
}
