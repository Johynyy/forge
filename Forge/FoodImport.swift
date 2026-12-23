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

// MARK: - Erinnerungen als Eingang

extension FoodImport {
    /// Erinnerung von Claude. Titel: `FORGE 650;35;25;70 Reis mit Rind` (kcal;Eiweiss;Fett;Kohlenhydrate Name).
    /// Steht in Titel oder Notiz ein forge://essen-Link, gilt dieser (dort sind die einzelnen Lebensmittel drin).
    static func parse(reminder title: String, notes: String?) -> FoodImport? {
        var title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.lowercased().hasPrefix("forge") else { return nil }
        if let link = parse(text: notes ?? "") ?? parse(text: title) { return link }
        // Tausender wie 1'200 zusammenziehen, sonst würden daraus 200 kcal.
        title = title.replacingOccurrences(of: #"(?<=\d)['’](?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"(?<![\d.,;])(\d)[.,](\d{3})(?=\s*;)"#, with: "$1$2", options: .regularExpression)
        let number = #"(\d+(?:[.,]\d+)?)"#
        guard let regex = try? NSRegularExpression(pattern: [number, number, number, number].joined(separator: #"\s*;\s*"#)),
              let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
              let all = Range(match.range, in: title) else { return nil }
        let values = (1...4).compactMap { i in
            Range(match.range(at: i), in: title).flatMap { Double(title[$0].replacingOccurrences(of: ",", with: ".")) }
        }
        guard values.count == 4, values[0] > 0, values[0] < 10000 else { return nil }
        let rest = (title[..<all.lowerBound].dropFirst(5) + " " + title[all.upperBound...])
            .trimmingCharacters(in: CharacterSet(charactersIn: " :;,.-–|\n"))
        let name = rest.isEmpty ? "Mahlzeit" : String(rest.prefix(80))
        let macros = Macros(kcal: values[0], protein: values[1], carbs: values[3], fat: values[2])
        return FoodImport(title: name, meal: nil, items: [FoodItem(name: name, grams: nil, macros: macros)],
                          confidence: nil, note: notes.flatMap { $0.isEmpty ? nil : String($0.prefix(300)) })
    }

    /// Zeitpunkt aus der Fälligkeit. Hat sie keine Uhrzeit (nur ein Tag), wäre das Mitternacht:
    /// Am Tag der Erinnerung zählt dann, wann sie entstand, an einem anderen Tag der Mittag.
    static func mealTime(_ due: DateComponents?, created: Date) -> Date? {
        let cal = Calendar.current
        guard let due, let date = cal.date(from: due) else { return nil }
        if due.hour != nil { return date }
        return cal.isDate(date, inSameDayAs: created) ? created : cal.date(bySettingHour: 12, minute: 0, second: 0, of: date)
    }

    /// Fälligkeit in der Vergangenheit = Zeitpunkt des Essens (z. B. „gestern Abend“), sonst zählt, wann die Erinnerung entstand.
    func entry(due: Date?, created: Date, now: Date = Date()) -> FoodEntry {
        let date = min(due.flatMap { $0 <= now ? $0 : nil } ?? created, now)
        return FoodEntry(date: date, meal: meal ?? .at(date), title: title, items: items,
                         note: note ?? "Von Claude geschätzt.", confidence: confidence)
    }

    /// Einmal in Claude einfügen, damit Claude das Format kennt.
    static let instructions = """
    Merke dir das für meine App FORGE (ergänze damit auch meinen Skill für Essensfotos, falls es einen gibt):

    Wenn ich dir ein Foto von Essen schicke oder schreibe, was ich gegessen habe, schätze Kalorien, Eiweiss, Fett und Kohlenhydrate. \
    Lege dann sofort und ohne nachzufragen eine Apple-Erinnerung an, eine pro Mahlzeit.

    Titel, genau in diesem Format (nur ganze Zahlen, Reihenfolge kcal;Eiweiss;Fett;Kohlenhydrate, dann der Name):
    FORGE 650;35;25;70 Reis mit Rind

    Fälligkeit: der Zeitpunkt, an dem ich gegessen habe. Ohne Angabe: jetzt.

    Ändere ich später etwas an einer Mahlzeit, sag mir, dass ich den Eintrag in FORGE anpassen soll, und lege keine zweite Erinnerung an.
    """
}
