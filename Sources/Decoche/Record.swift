import Foundation

/// Le record (Erwan, 24/10 : « un système de score, dans le sens un record, quelque chose qui représente un objectif »).
///
/// L'objectif, c'est le chrono : le meilleur temps pour libérer l'encoche, gardé pour chaque difficulté. Un combat de boss
/// se mesure au temps qu'on met à le gagner (oser rester dessous, rattraper ses curseurs au vol, prendre les bons bonus),
/// et le chrono est un objet du Mac : il court dans la barre des menus, juste à droite de l'encoche où vit le monstre.
/// Avant la première victoire dans une difficulté, l'objectif est la meilleure tentative : la plus grosse part de sa vie
/// qu'on lui a retirée. Le robot (captures, vitrine, démo) ne touche jamais aux records.
enum Record {
    enum Resultat {
        /// Première victoire dans cette difficulté.
        case premier(Int)
        /// Record battu (le temps, l'ancien record).
        case nouveau(Int, ancien: Int)
        /// Gagné, sans battre le record.
        case gagne(Int, record: Int)
        /// Perdu : la part de sa vie qu'il lui restait (en %), et ce qui sert d'objectif.
        case perdu(reste: Int, record: Int?, tentative: Int?, mieux: Bool)
    }

    private static func cle(_ d: Difficulte, _ quoi: String) -> String { "record.\(quoi).\(d.titre.lowercased())" }

    /// Le meilleur temps, en secondes.
    static func temps(_ d: Difficulte) -> Int? { UserDefaults.standard.object(forKey: cle(d, "temps")) as? Int }

    /// Sans victoire : la plus grosse part de sa vie retirée, en %.
    static func tentative(_ d: Difficulte) -> Int? { UserDefaults.standard.object(forKey: cle(d, "tentative")) as? Int }

    /// Une partie finie : ce qu'elle vaut face au record (enregistré si `enregistrer`).
    static func noter(gagne: Bool, secondes: Int, reste: Int, _ d: Difficulte, enregistrer: Bool) -> Resultat {
        let ud = UserDefaults.standard
        if gagne {
            guard let r = temps(d) else {
                if enregistrer { ud.set(secondes, forKey: cle(d, "temps")) }
                return .premier(secondes)
            }
            guard secondes < r else { return .gagne(secondes, record: r) }
            if enregistrer { ud.set(secondes, forKey: cle(d, "temps")) }
            return .nouveau(secondes, ancien: r)
        }
        let retire = 100 - reste
        let t = tentative(d)
        let mieux = temps(d) == nil && retire > (t ?? 0)
        if mieux, enregistrer { ud.set(retire, forKey: cle(d, "tentative")) }
        return .perdu(reste: reste, record: temps(d), tentative: t, mieux: mieux)
    }

    /// « 1 min 46 », ou « 52 s ».
    static func duree(_ s: Int) -> String { s >= 60 ? "\(s / 60) min \(String(format: "%02d", s % 60))" : "\(s) s" }

    /// « 1:46 », pour le chrono.
    static func chrono(_ s: Int) -> String { "\(s / 60):\(String(format: "%02d", s % 60))" }

    private static func pourcent(_ p: Int) -> String { "\(p)\u{202F}%" }

    /// La phrase de l'accueil : l'objectif, pour la difficulté choisie.
    static func accueil(_ d: Difficulte) -> String {
        if let r = temps(d) { return "Ton record à battre : \(duree(r))" }
        if let t = tentative(d) { return "Ta meilleure tentative : \(pourcent(t)) de sa vie" }
        return "Le monstre de l'encoche se défend."
    }

    /// La phrase de fin : le temps, et l'objectif atteint ou pas.
    static func bilan(_ r: Resultat) -> String {
        switch r {
        case .premier(let s): return "Encoche libérée en \(duree(s)) : ton record"
        case .nouveau(let s, let a): return "Nouveau record : \(duree(s)), \(a - s) s de mieux"
        case .gagne(let s, let rec): return "Libérée en \(duree(s)) · record \(duree(rec))"
        case .perdu(let reste, let rec, let t, let mieux):
            if rec != nil { return "À la corbeille : il lui restait \(pourcent(reste))" }
            if mieux { return "Il lui restait \(pourcent(reste)) : ta meilleure tentative" }
            if let t { return "Il lui restait \(pourcent(reste)) · meilleure : \(pourcent(t))" }
            return "Il lui restait \(pourcent(reste)) de sa vie"
        }
    }
}
