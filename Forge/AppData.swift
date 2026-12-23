import Foundation

/// Alles, was FORGE speichert. Eine JSON-Datei im Dokumente-Ordner der App.
struct AppData: Codable {
    /// Aktuelle Fassung des mitgelieferten Trainingsplans. Ältere Dateien haben keinen oder einen kleineren Wert.
    static let currentPlanVersion = 4

    var plans: [WorkoutPlan] = []
    var logs: [WorkoutLog] = []
    var customExercises: [Exercise] = []
    var body: [BodyEntry] = []
    var settings = AppSettings()
    var seeded = false
    var foods: [FoodEntry] = []
    var water: [String: Int] = [:]
    var bodyScans: [BodyScan] = []
    var planVersion = 0

    init() {}

    // Fehlende Felder (ältere Datei) bekommen den Standardwert, statt das Laden scheitern zu lassen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        plans = try c.decodeIfPresent([WorkoutPlan].self, forKey: .plans) ?? []
        logs = try c.decodeIfPresent([WorkoutLog].self, forKey: .logs) ?? []
        customExercises = try c.decodeIfPresent([Exercise].self, forKey: .customExercises) ?? []
        body = try c.decodeIfPresent([BodyEntry].self, forKey: .body) ?? []
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        seeded = try c.decodeIfPresent(Bool.self, forKey: .seeded) ?? false
        foods = try c.decodeIfPresent([FoodEntry].self, forKey: .foods) ?? []
        water = try c.decodeIfPresent([String: Int].self, forKey: .water) ?? [:]
        bodyScans = try c.decodeIfPresent([BodyScan].self, forKey: .bodyScans) ?? []
        planVersion = try c.decodeIfPresent(Int.self, forKey: .planVersion) ?? 0
    }

    static func read(_ url: URL) -> AppData? {
        guard let raw = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder.forge.decode(AppData.self, from: raw)
    }

    /// Neuen Standardplan übernehmen. Eigene Notizen (z. B. Sitzhöhe) wandern pro Übung mit.
    /// Trainings, Gewichte, Rekorde und alles andere bleiben unberührt.
    mutating func adoptCurrentPlan() {
        var notes: [String: String] = [:]
        for plan in plans { for e in plan.exercises where !e.note.isEmpty { notes[e.exerciseId] = e.note } }
        plans = SamplePlans.all.map { plan in
            var plan = plan
            for i in plan.exercises.indices { plan.exercises[i].note = notes[plan.exercises[i].exerciseId] ?? "" }
            return plan
        }
        settings.trainingDays = SamplePlans.trainingDays
        planVersion = AppData.currentPlanVersion
        seeded = true
    }
}

/// Dateien und automatische Sicherungen im Dokumente-Ordner der App.
enum Storage {
    static let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    static let main = folder.appendingPathComponent("forge-data.json")
    static let activeWorkout = folder.appendingPathComponent("forge-active-workout.json")
    /// Stand vor der Umstellung auf den neuen Plan. Wird einmal geschrieben und nie überschrieben.
    static let beforeNewPlan = folder.appendingPathComponent("forge-vor-neuem-plan.json")

    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Schreibt die Sicherung und liest sie zur Kontrolle wieder ein. Nur bei `true` darf umgestellt werden.
    static func secureBeforeNewPlan(_ raw: Data) -> Bool {
        if FileManager.default.fileExists(atPath: beforeNewPlan.path) { return true }
        do {
            try write(raw, to: beforeNewPlan)
            return try Data(contentsOf: beforeNewPlan) == raw
        } catch { return false }
    }

    /// Eine Kopie pro Wochentag: so gibt es immer die letzten 7 Tage, falls die Hauptdatei beschädigt wird.
    /// Kommt am selben Tag ein Training dazu, wird die Kopie erneuert. Werden es weniger, bleibt sie, wie sie ist.
    static func dailyCopy(_ encoded: Data, workouts: Int) {
        let defaults = UserDefaults.standard
        let today = AppStore.dayKeyFormatter.string(from: Date())
        let copied = defaults.object(forKey: "autoCopyWorkouts") as? Int ?? -1
        guard defaults.string(forKey: "autoCopyDay") != today || workouts > copied else { return }
        let weekday = Calendar.current.component(.weekday, from: Date())
        if (try? write(encoded, to: folder.appendingPathComponent("forge-auto-\(weekday).json"))) != nil {
            defaults.set(today, forKey: "autoCopyDay")
            defaults.set(workouts, forKey: "autoCopyWorkouts")
        }
    }

    /// Nach dem Laden eines Backups gehört der neue Stand in die Tageskopie. Der alte liegt schon in einer eigenen Datei.
    static func renewDailyCopy() { UserDefaults.standard.removeObject(forKey: "autoCopyDay") }

    /// Bester Stand, wenn die Hauptdatei nicht lesbar ist: die neueste Tageskopie, sonst die neueste andere Sicherung.
    static func newestReadable() -> AppData? {
        let all = backups()
        guard let best = all.first(where: { $0.title == autoTitle }) ?? all.first else { return nil }
        return AppData.read(best.url)
    }

    private static let autoTitle = "Automatische Tageskopie"

    struct Backup: Identifiable {
        let url: URL
        let title: String
        let date: Date
        let workouts: Int
        var id: String { url.lastPathComponent }
    }

    /// Alle lesbaren Sicherungen auf dem iPhone, neueste zuerst.
    static func backups() -> [Backup] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.compactMap { url -> Backup? in
            let name = url.lastPathComponent
            // Über den Namen vergleichen: iOS nennt denselben Ordner einmal /var und einmal /private/var.
            guard name.hasSuffix(".json"), name.hasPrefix("forge-"),
                  name != main.lastPathComponent, name != activeWorkout.lastPathComponent,
                  let data = AppData.read(url) else { return nil }
            let title: String
            if name == beforeNewPlan.lastPathComponent { title = "Vor dem neuen Plan" }
            else if name.contains("before-restore") { title = "Vor dem Laden eines Backups" }
            else if name.contains("auto") { title = autoTitle }
            else { title = "Sicherheitskopie" }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            return Backup(url: url, title: title, date: date, workouts: data.logs.count)
        }
        .sorted { $0.date > $1.date }
    }
}

extension JSONEncoder {
    static var forge: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }
}

extension JSONDecoder {
    static var forge: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
