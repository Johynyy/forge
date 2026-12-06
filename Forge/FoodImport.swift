import Foundation

/// Essen von aussen übernehmen, z. B. von Claude im Chat geschätzt.
///
/// Format (ein Link, Leerzeichen als %20):
/// forge://essen?titel=Pasta%20Bolognese&mahlzeit=abend&sicher=mittel&info=...
///     &item=Pasta;450;16;85;4;150&item=Sauce;250;14;8;17
/// item = Name;kcal;Eiweiss;Kohlenhydrate;Fett[;Gramm]
/// mahlzeit = frueh | mittag | abend | snack (optional, sonst nach Uhrzeit)
struct FoodImport: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var meal: MealType?
    var items: [FoodItem]
    var confidence: String?
    var note: String?

    var total: Macros { items.reduce(.zero) { $0 + $1.macros } }

    /// Sucht in beliebigem Text (z. B. Zwischenablage) nach einem forge://essen-Link.
    static func parse(text: String) -> FoodImport? {
        guard let start = text.range(of: "forge://", options: .caseInsensitive) else { return nil }
        var link = String(text[start.lowerBound...])
        if let end = link.firstIndex(where: { $0 == "\n" || $0 == "\r" || $0 == "`" || $0 == ")" || $0 == ">" }) {
            link = String(link[..<end])
        }
        link = link.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "%20")
        guard let url = URL(string: link) else { return nil }
        return parse(url: url)
    }

    static func parse(url: URL) -> FoodImport? {
        guard url.scheme?.lowercased() == "forge", url.host?.lowercased() == "essen",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let q = comps.queryItems ?? []
        func value(_ name: String) -> String? {
            q.first { $0.name.lowercased() == name }?.value?.trimmingCharacters(in: .whitespaces)
        }
        func number(_ s: String?) -> Double? {
            guard let s else { return nil }
            return Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
        }
        let items: [FoodItem] = q.filter { $0.name.lowercased() == "item" }.compactMap { qi in
            let parts = (qi.value ?? "").split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 2, let kcal = number(parts[1]), kcal >= 0, kcal < 10000 else { return nil }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            func part(_ i: Int) -> Double { parts.count > i ? max(0, number(parts[i]) ?? 0) : 0 }
            return FoodItem(name: name.isEmpty ? "Essen" : String(name.prefix(80)),
                            grams: parts.count > 5 ? number(parts[5]) : nil,
                            macros: Macros(kcal: kcal, protein: part(2), carbs: part(3), fat: part(4)))
        }
        guard !items.isEmpty else { return nil }
        let meal: MealType?
        switch value("mahlzeit")?.lowercased() {
        case "frueh", "früh", "fruehstueck", "frühstück": meal = .fruehstueck
        case "mittag": meal = .mittag
        case "abend": meal = .abend
        case "snack": meal = .snack
        default: meal = nil
        }
        let title = value("titel").flatMap { $0.isEmpty ? nil : String($0.prefix(80)) }
            ?? items.map(\.name).joined(separator: ", ")
        return FoodImport(title: title, meal: meal, items: items,
                          confidence: value("sicher").map { $0.lowercased() },
                          note: value("info").map { String($0.prefix(300)) })
    }
}
