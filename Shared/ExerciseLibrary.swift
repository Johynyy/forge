import Foundation

/// Lädt die eingebaute Übungsliste (Exercises.txt) einmalig.
enum ExerciseLibrary {
    static let builtIn: [Exercise] = load()

    /// Namen wie im Trainingsplan. Die ID (aus Exercises.txt) bleibt gleich, darum bleiben Verlauf und Rekorde erhalten.
    private static let planNames: [String: String] = [
        "latziehen-breit": "Latzug zur Brust (breit)",
        "seitheben-stehend-maschine": "Seitheben (Maschine)",
        "seitheben-maschine": "Seitheben sitzend (Maschine)",
        "trizepsdruecken-am-kabel-seil": "Trizeps-Pushdown (Kabel)",
        "trizepsdruecken-am-kabel-stange": "Trizeps-Pushdown (Kabel, Stange)",
        "kabelcurls-stange": "Bizeps-Curls (Kabel)",
        "wadenheben-an-der-beinpresse": "Wadenheben (Beinpresse)",
        "rudermaschine-brust-gestuetzt": "Rudern (Maschine)",
        "schraege-brustpresse-maschine": "Schrägbank-Brustpresse",
        "beinbeuger-sitzend": "Beinbeuger-Maschine",
        "seitheben-am-kabel-einarmig": "Seitheben Kabel (einarmig)",
        "reverse-butterfly-maschine": "Butterfly Reverse",
        "hammercurls-am-kabel-seil": "Hammer Curls (Seil)",
        "rueckenstrecker-hyperextension": "Rückenstrecker",
        "latziehen-eng-neutral": "Latzug eng (V-Griff)",
        "dip-maschine-sitzend": "Dip-Maschine (sitzend)",
        "beinstrecker-maschine": "Beinstrecker-Maschine",
        "crunch-maschine": "Bauch-Crunches (Maschine)"
    ]

    private static let byId: [String: Exercise] = Dictionary(builtIn.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    static func exercise(_ id: String, custom: [Exercise] = []) -> Exercise? {
        custom.first { $0.id == id } ?? byId[id]
    }

    private static let builtInSorted = builtIn.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }

    static func all(custom: [Exercise]) -> [Exercise] {
        custom.isEmpty ? builtInSorted
            : (custom + builtIn).sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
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
            result.append(Exercise(id: id, name: planNames[id] ?? p[0], primary: primary, secondary: secondary,
                                   equipment: Equipment.fromCode(p[3]),
                                   mechanic: p[4] == "C" ? .compound : .isolation))
        }
        return result
    }
}
