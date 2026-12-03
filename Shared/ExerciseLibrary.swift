import Foundation

/// Lädt die eingebaute Übungsliste (Exercises.txt) einmalig.
enum ExerciseLibrary {
    static let builtIn: [Exercise] = load()

    private static let byId: [String: Exercise] = Dictionary(builtIn.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    static func exercise(_ id: String, custom: [Exercise] = []) -> Exercise? {
        custom.first { $0.id == id } ?? byId[id]
    }

    static func all(custom: [Exercise]) -> [Exercise] {
        (custom + builtIn).sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    static func slug(_ s: String) -> String {
        let lower = s.lowercased()
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
        let allowed = lower.map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        return allowed.replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    private static func load() -> [Exercise] {
        guard let url = Bundle.main.url(forResource: "Exercises", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var result: [Exercise] = []
        var used = Set<String>()
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let p = line.components(separatedBy: "|")
            guard p.count == 5 else { continue }
            var id = slug(p[0])
            while used.contains(id) { id += "-2" }
            used.insert(id)
            let primary = p[1].split(separator: ",").compactMap { Muscle.fromCode(String($0)) }
            let secondary = p[2].split(separator: ",").compactMap { Muscle.fromCode(String($0)) }
            result.append(Exercise(id: id, name: p[0], primary: primary, secondary: secondary,
                                   equipment: Equipment.fromCode(p[3]),
                                   mechanic: p[4] == "C" ? .compound : .isolation))
        }
        return result
    }
}
