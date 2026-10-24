import Foundation

/// La difficulté (Erwan : « il devrait y avoir un segment control pour la difficulté »), choisie dans le mini menu et
/// retenue d'une partie à l'autre. Ses leviers : la vie du monstre, le rythme de ses attaques, la charge du laser (le
/// temps de le voir venir), l'attente entre deux bonus. Sa vie a baissé quand le « +1 » est devenu temporaire (moins
/// de curseurs : 2 min 10 au lieu de 1 min 46 en normal). Robot, 15 parties chacune (24/10) : normal 15/15 en 1 min 46
/// (médiane), difficile 12/15 en 2 min 16 ; curseurs réduits d’un quart (24/10) : normal 15/15 en 1 min 53. Le monstre
/// redessiné par Erwan (24/10) a doublé de taille : les parties s’allongeaient (normal 2 min 23, difficile 3 min 20), sa
/// vie est passée de 38/50/55 à 30/40/44 : facile 1 min 07, normal 15/15 en 1 min 54, difficile 12/15 en 2 min 47.
enum Difficulte: Int, CaseIterable {
    case facile, normal, difficile

    var titre: String { ["Facile", "Normal", "Difficile"][rawValue] }
    /// Sa vie, en coups de curseur.
    var vie: Double { [30, 40, 44][rawValue] }
    /// Le temps entre deux de ses attaques, multiplié.
    var rythme: Double { [1.3, 1, 0.82][rawValue] }
    /// La charge du laser, en secondes.
    var charge: Double { [1.2, 0.8, 0.6][rawValue] }
    /// L'attente entre deux bonus, en secondes.
    var bonus: ClosedRange<Double> { [7...11, 10...15, 13...18][rawValue] }

    /// Pour les captures et la vitrine (--difficulte) : imposée, sans toucher au choix enregistré.
    static var imposee: Difficulte?

    static var actuelle: Difficulte {
        get { imposee ?? Difficulte(rawValue: UserDefaults.standard.object(forKey: "difficulte") as? Int ?? 1) ?? .normal }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "difficulte") }
    }

    /// --difficulte facile|normal|difficile, s'il est donné.
    static func depuisArguments() {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--difficulte"), i + 1 < a.count else { return }
        imposee = allCases.first { $0.titre.lowercased() == a[i + 1].lowercased() }
    }
}
