import Foundation

// MARK: - Muskeln

enum MuscleRegion: String, CaseIterable, Identifiable, Codable {
    case brust, ruecken, schultern, arme, bauch, beine
    var id: String { rawValue }
    var name: String {
        switch self {
        case .brust: return "Brust"
        case .ruecken: return "Rücken"
        case .schultern: return "Schultern"
        case .arme: return "Arme"
        case .bauch: return "Bauch"
        case .beine: return "Beine"
        }
    }
}

enum Muscle: String, Codable, CaseIterable, Identifiable {
    case brust, schulterVorne, schulterSeite, schulterHinten, bizeps, trizeps, unterarme
    case bauch, seitBauch, trapez, latissimus, obererRuecken, untererRuecken
    case gesaess, quadrizeps, beinbizeps, adduktoren, abduktoren, waden

    var id: String { rawValue }

    var name: String {
        switch self {
        case .brust: return "Brust"
        case .schulterVorne: return "Vordere Schulter"
        case .schulterSeite: return "Seitliche Schulter"
        case .schulterHinten: return "Hintere Schulter"
        case .bizeps: return "Bizeps"
        case .trizeps: return "Trizeps"
        case .unterarme: return "Unterarme"
        case .bauch: return "Bauch"
        case .seitBauch: return "Seitliche Bauchmuskeln"
        case .trapez: return "Trapez / Nacken"
        case .latissimus: return "Latissimus"
        case .obererRuecken: return "Oberer Rücken"
        case .untererRuecken: return "Unterer Rücken"
        case .gesaess: return "Gesäss"
        case .quadrizeps: return "Oberschenkel vorne"
        case .beinbizeps: return "Oberschenkel hinten"
        case .adduktoren: return "Adduktoren"
        case .abduktoren: return "Abduktoren"
        case .waden: return "Waden"
        }
    }

    var region: MuscleRegion {
        switch self {
        case .brust: return .brust
        case .schulterVorne, .schulterSeite, .schulterHinten: return .schultern
        case .bizeps, .trizeps, .unterarme: return .arme
        case .bauch, .seitBauch: return .bauch
        case .trapez, .latissimus, .obererRuecken, .untererRuecken: return .ruecken
        case .gesaess, .quadrizeps, .beinbizeps, .adduktoren, .abduktoren, .waden: return .beine
        }
    }

    /// Kleinere Zahl = grosser Muskel = gehört im Training eher nach vorne.
    var priority: Int {
        switch self {
        case .quadrizeps, .gesaess: return 0
        case .beinbizeps, .latissimus, .obererRuecken, .brust, .untererRuecken: return 1
        case .schulterVorne, .trapez, .adduktoren: return 2
        case .schulterSeite, .schulterHinten, .trizeps, .bizeps, .abduktoren: return 3
        case .waden, .unterarme: return 4
        case .bauch, .seitBauch: return 5
        }
    }

    static func fromCode(_ code: String) -> Muscle? {
        let map: [String: Muscle] = [
            "br": .brust, "sv": .schulterVorne, "ss": .schulterSeite, "sh": .schulterHinten,
            "bi": .bizeps, "tr": .trizeps, "ua": .unterarme, "ba": .bauch, "sb": .seitBauch,
            "tz": .trapez, "lat": .latissimus, "or": .obererRuecken, "ur": .untererRuecken,
            "ge": .gesaess, "qu": .quadrizeps, "bb": .beinbizeps, "ad": .adduktoren,
            "ab": .abduktoren, "wa": .waden
        ]
        return map[code]
    }
}

// MARK: - Geräte

enum Equipment: String, Codable, CaseIterable, Identifiable {
    case langhantel, kurzhantel, maschine, kabel, koerpergewicht, szStange, kettlebell, multipresse, band, sonstiges

    var id: String { rawValue }

    var name: String {
        switch self {
        case .langhantel: return "Langhantel"
        case .kurzhantel: return "Kurzhantel"
        case .maschine: return "Maschine"
        case .kabel: return "Kabelzug"
        case .koerpergewicht: return "Körpergewicht"
        case .szStange: return "SZ-Stange"
        case .kettlebell: return "Kettlebell"
        case .multipresse: return "Multipresse"
        case .band: return "Band"
        case .sonstiges: return "Sonstiges"
        }
    }

    /// Standard-Gewichtssprung. Pro Übung im Plan änderbar.
    var defaultIncrement: Double {
        switch self {
        case .langhantel, .szStange, .multipresse, .kabel, .koerpergewicht, .sonstiges: return 2.5
        case .kurzhantel: return 2.0
        case .maschine: return 5.0
        case .kettlebell: return 4.0
        case .band: return 1.0
        }
    }

    static func fromCode(_ code: String) -> Equipment {
        let map: [String: Equipment] = [
            "LH": .langhantel, "KH": .kurzhantel, "M": .maschine, "K": .kabel, "KG": .koerpergewicht,
            "SZ": .szStange, "KB": .kettlebell, "MP": .multipresse, "B": .band, "S": .sonstiges
        ]
        return map[code] ?? .sonstiges
    }
}

enum Mechanic: String, Codable {
    case compound, isolation
    var name: String { self == .compound ? "Grundübung" : "Isolationsübung" }
}

// MARK: - Übung

struct Exercise: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var primary: [Muscle]
    var secondary: [Muscle]
    var equipment: Equipment
    var mechanic: Mechanic
    var isCustom: Bool = false

    var mainRegion: MuscleRegion { primary.first?.region ?? .bauch }
}

// MARK: - Trainingsplan

struct PlanExercise: Identifiable, Codable, Hashable {
    var id = UUID()
    var exerciseId: String
    var sets: Int = 3
    var warmupSets: Int = 0
    var repMin: Int = 8
    var repMax: Int = 12
    var restSeconds: Int = 120
    /// Eigener Gewichtssprung für diese Übung (nil = Standard des Geräts).
    var increment: Double? = nil
    var note: String = ""
    /// Supersatz: direkt nach dieser Übung ohne Pause die nächste Übung im Plan, dann erst Pause.
    /// Optional, damit ältere gespeicherte Pläne weiter gelesen werden können.
    var supersetWithNext: Bool? = nil
    /// „Worauf achten“: Tipp zur Ausführung, im Training sichtbar.
    var cue: String? = nil
    /// Erklärvideo (YouTube-Link) und wer es gemacht hat.
    var videoURL: String? = nil
    var videoSource: String? = nil
}

extension WorkoutPlan {
    /// Gehört die Übung an Position i zu einem Supersatz (mit der vorherigen oder nächsten)?
    func isInSuperset(_ i: Int) -> Bool {
        guard exercises.indices.contains(i) else { return false }
        return exercises[i].supersetWithNext == true || (i > 0 && exercises[i - 1].supersetWithNext == true)
    }
}

struct WorkoutPlan: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var exercises: [PlanExercise] = []
    /// Kurze Erklärung zum Plan (z. B. warum diese Reihenfolge).
    var info: String? = nil
    /// Geschätzte Dauer, z. B. „ca. 60–65 Min“.
    var durationText: String? = nil
}

// MARK: - Protokoll

enum SetType: String, Codable, CaseIterable {
    case warmup, normal, drop
    var short: String {
        switch self {
        case .warmup: return "A"
        case .normal: return ""
        case .drop: return "D"
        }
    }
    var name: String {
        switch self {
        case .warmup: return "Aufwärmsatz"
        case .normal: return "Arbeitssatz"
        case .drop: return "Dropsatz"
        }
    }
}

struct LoggedSet: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: SetType = .normal
    var weight: Double
    var reps: Int
    /// Optional: Wiederholungen „im Tank“ (0 = bis zum Versagen).
    var rir: Int? = nil
    var completed: Bool = true
}

struct LoggedExercise: Identifiable, Codable, Hashable {
    var id = UUID()
    var exerciseId: String
    var sets: [LoggedSet]

    var workSets: [LoggedSet] { sets.filter { $0.completed && $0.type != .warmup } }
}

struct WorkoutLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var planId: UUID?
    var planName: String
    var start: Date
    var end: Date
    var exercises: [LoggedExercise]
    var avgHeartRate: Double? = nil
    var maxHeartRate: Double? = nil
    var activeEnergy: Double? = nil
    var source: String = "phone"
    /// Gefühl nach dem Training: "leicht", "passt" oder "schwer".
    var feeling: String? = nil
    /// Tagesform vor dem Training: "top", "normal" oder "leicht" (leichter Tag).
    var readiness: String? = nil

    var duration: TimeInterval { end.timeIntervalSince(start) }
    var volume: Double {
        exercises.flatMap(\.workSets).reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
    var workSetCount: Int { exercises.reduce(0) { $0 + $1.workSets.count } }
}

// MARK: - Körper

struct BodyEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var weight: Double?
    var arm: Double?
    var waist: Double?
}

// MARK: - Sync zwischen Handy und Uhr

struct WatchContext: Codable {
    var plans: [WorkoutPlan]
    var customExercises: [Exercise]
    /// Letzte Sätze je Übung (für Gewichtsvorschläge auf der Uhr).
    var lastSets: [String: [LoggedSet]]
    var sentAt: Date
}

// MARK: - Formatierung

enum Fmt {
    static func weight(_ w: Double) -> String {
        if w == w.rounded() { return String(Int(w)) }
        return String(format: "%.2f", w)
            .replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }

    static func duration(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    static func number(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_CH")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? String(Int(v))
    }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_CH")
        f.dateFormat = "EEE, d. MMM"
        return f
    }()
}
