import AppKit
import Carbon

/// Les touches du jeu : les flèches, et les touches de jeu classiques (Erwan : « que ça marche avec Z Q S D comme les
/// jeux normaux »). On les prend par leur place sur le clavier, pas par leur lettre : Z Q S D sur un clavier AZERTY,
/// W A S D sur un QWERTY ; le rappel des commandes affiche les lettres du clavier de la personne.
enum Clavier {
    static let gauche: Set<UInt16> = [123, 0]
    static let droite: Set<UInt16> = [124, 2]
    static let haut: Set<UInt16> = [126, 13]
    static let bas: Set<UInt16> = [125, 1]
    static let espace: UInt16 = 49

    /// « ← → ou Q D  bouger    ↑ ou Z  sauter    espace  lancer un curseur » (avec les lettres de ce clavier).
    static var aide: String {
        "← → ou \(lettre(0)) \(lettre(2))  bouger    ↑ ou \(lettre(13))  sauter    espace  lancer un curseur"
    }

    /// La lettre que porte cette touche sur le clavier de la personne (Q pour la touche 0 en AZERTY, A en QWERTY).
    static func lettre(_ code: UInt16) -> String {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let donnees = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var mort: UInt32 = 0
        var car = [UniChar](repeating: 0, count: 4)
        var n = 0
        donnees.withUnsafeBytes { brut in
            guard let disposition = brut.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
            UCKeyTranslate(disposition, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                           OptionBits(kUCKeyTranslateNoDeadKeysBit), &mort, car.count, &n, &car)
        }
        return n > 0 ? String(utf16CodeUnits: car, count: n).uppercased() : "?"
    }
}
