import Foundation
import SwiftUI
import WidgetKit

struct AppSettings: Codable, Hashable {
    var defaultRest: Int = 120
    var heightCm: Double? = nil
    var birthYear: Int? = nil
    var trainingReminder = false
    /// "m" oder "w" (nur für die Formel, falls Apple Health keine Werte liefert).
    var sex: String = "m"
    /// Kalorienüberschuss für den Muskelaufbau.
    var surplus: Int = 400
    var mealReminder = false
    /// Wochentage fürs Training (1 = Sonntag, 2 = Montag … 7 = Samstag).
    var trainingDays: [Int] = [2, 4, 6]
    var trainingHour: Int = 17
    var waterGoal: Int = 2500
    /// "gemini" (gratis) oder "claude" (eigener Schlüssel, kostenpflichtig).
    var aiProvider: String = "gemini"
    var claudeModel: String = "claude-opus-5-5"
    var weeklyReport = true
    /// Lockere Woche aktiv bis …
    var deloadUntil: Date? = nil
    /// Vorschlag „lockere Woche“ erst wieder ab …
    var deloadSnoozeUntil: Date? = nil
    /// Ende der letzten lockeren Woche.
    var lastDeloadEnd: Date? = nil
    /// Trainings vom Handy in Apple Health speichern.
    var saveToHealth = true

    init() {}

    // Fehlende Felder (ältere Datei) bekommen den Standardwert, statt das Laden scheitern zu lassen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        defaultRest = try c.decodeIfPresent(Int.self, forKey: .defaultRest) ?? d.defaultRest
        heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm)
        birthYear = try c.decodeIfPresent(Int.self, forKey: .birthYear)
        trainingReminder = try c.decodeIfPresent(Bool.self, forKey: .trainingReminder) ?? d.trainingReminder
        sex = try c.decodeIfPresent(String.self, forKey: .sex) ?? d.sex
        surplus = try c.decodeIfPresent(Int.self, forKey: .surplus) ?? d.surplus
        mealReminder = try c.decodeIfPresent(Bool.self, forKey: .mealReminder) ?? d.mealReminder
        trainingDays = try c.decodeIfPresent([Int].self, forKey: .trainingDays) ?? d.trainingDays
        trainingHour = try c.decodeIfPresent(Int.self, forKey: .trainingHour) ?? d.trainingHour
        waterGoal = try c.decodeIfPresent(Int.self, forKey: .waterGoal) ?? d.waterGoal
        aiProvider = try c.decodeIfPresent(String.self, forKey: .aiProvider) ?? d.aiProvider
        claudeModel = try c.decodeIfPresent(String.self, forKey: .claudeModel) ?? d.claudeModel
        weeklyReport = try c.decodeIfPresent(Bool.self, forKey: .weeklyReport) ?? d.weeklyReport
        deloadUntil = try c.decodeIfPresent(Date.self, forKey: .deloadUntil)
        deloadSnoozeUntil = try c.decodeIfPresent(Date.self, forKey: .deloadSnoozeUntil)
        lastDeloadEnd = try c.decodeIfPresent(Date.self, forKey: .lastDeloadEnd)
        saveToHealth = try c.decodeIfPresent(Bool.self, forKey: .saveToHealth) ?? d.saveToHealth
    }
}

private struct AppData: Codable {
    var plans: [WorkoutPlan] = []
    var logs: [WorkoutLog] = []
    var customExercises: [Exercise] = []
    var body: [BodyEntry] = []
    var settings = AppSettings()
    var seeded = false
    var foods: [FoodEntry] = []
    var water: [String: Int] = [:]
    var bodyScans: [BodyScan] = []
    /// Geräte im eigenen Gym (nil = noch nie gespeichert → Liste aus den Fotos).
    var gym: [GymMachine]? = nil

    init(plans: [WorkoutPlan], logs: [WorkoutLog], customExercises: [Exercise], body: [BodyEntry],
         settings: AppSettings, seeded: Bool, foods: [FoodEntry], water: [String: Int], bodyScans: [BodyScan],
         gym: [GymMachine]? = nil) {
        self.plans = plans; self.logs = logs; self.customExercises = customExercises; self.body = body
        self.settings = settings; self.seeded = seeded; self.foods = foods; self.water = water; self.bodyScans = bodyScans
        self.gym = gym
    }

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
        gym = try c.decodeIfPresent([GymMachine].self, forKey: .gym)
    }
}

/// Alle Daten der App. Gespeichert als JSON-Datei auf dem iPhone.
final class AppStore: ObservableObject {
    @Published var plans: [WorkoutPlan] = [] { didSet { changed() } }
    @Published var logs: [WorkoutLog] = [] { didSet { changed() } }
    @Published var customExercises: [Exercise] = [] { didSet { changed() } }
    @Published var body: [BodyEntry] = [] { didSet { changed() } }
    @Published var settings = AppSettings() { didSet { changed() } }
    @Published var foods: [FoodEntry] = [] { didSet { changed() } }
    @Published var water: [String: Int] = [:] { didSet { changed() } }
    @Published var bodyScans: [BodyScan] = [] { didSet { changed() } }
    @Published var gym: [GymMachine] = [] { didSet { changed() } }

    var onChange: (() -> Void)?
    private var loading = true
    private var seeded = false

    private let url: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("forge-data.json")
    }()

    init() {
        if let data = try? Data(contentsOf: url) {
            if let decoded = try? JSONDecoder.forge.decode(AppData.self, from: data) {
                plans = decoded.plans
                logs = decoded.logs
                customExercises = decoded.customExercises
                body = decoded.body
                settings = decoded.settings
                seeded = decoded.seeded
                foods = decoded.foods
                water = decoded.water
                bodyScans = decoded.bodyScans
                gym = decoded.gym ?? GymDefaults.load()
            } else {
                // Datei nicht lesbar: Sicherheitskopie anlegen, bevor irgendetwas überschrieben wird.
                let backup = url.deletingLastPathComponent()
                    .appendingPathComponent("forge-data-backup-\(Int(Date().timeIntervalSince1970)).json")
                try? data.write(to: backup)
                // Dann die automatische Tageskopie versuchen.
                let auto = url.deletingLastPathComponent().appendingPathComponent("forge-data-auto.json")
                if let autoData = try? Data(contentsOf: auto),
                   let decoded = try? JSONDecoder.forge.decode(AppData.self, from: autoData) {
                    plans = decoded.plans
                    logs = decoded.logs
                    customExercises = decoded.customExercises
                    body = decoded.body
                    settings = decoded.settings
                    seeded = decoded.seeded
                    foods = decoded.foods
                    water = decoded.water
                    bodyScans = decoded.bodyScans
                }
            }
        }
        if !seeded {
            plans = SamplePlans.all
            seeded = true
        }
        if gym.isEmpty && !UserDefaults.standard.bool(forKey: "gym-seeded") { gym = GymDefaults.load() }
        UserDefaults.standard.set(true, forKey: "gym-seeded")
        migratePlansToMachines()
        migrateAddAbs()
        migrateArmSupersets()
        migrateAssignMachines()
        if DemoData.isEnabled {
            plans = SamplePlans.all
            gym = GymDefaults.load()
            assignUniqueMachines()
            logs = DemoData.logs(for: plans, custom: customExercises)
            body = DemoData.body
            foods = DemoData.foods
            water = [dayKey(Date()): 1250]
            settings.heightCm = 180
            settings.birthYear = 2005
        }
        loading = false
        if !DemoData.isEnabled { save() }
    }

    /// Einmalig: Seitheben (Kurzhantel) → Seitheben stehend (Maschine), Rudern sitzend → Low Row.
    /// Verlauf bleibt erhalten, nur die Pläne werden angepasst.
    private func migratePlansToMachines() {
        let key = "migration-machines-v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let swaps = ["seitheben-kurzhantel": "seitheben-stehend-maschine",
                     "rudern-sitzend-maschine": "low-row-maschine"]
        for p in plans.indices {
            for e in plans[p].exercises.indices {
                if let new = swaps[plans[p].exercises[e].exerciseId] {
                    plans[p].exercises[e].exerciseId = new
                    plans[p].exercises[e].increment = 2.5
                }
            }
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    /// Einmalig: Ganzkörper mit Bauch. Plan A: Beinstrecker → Kabelcrunches, Plan C: Beinbeuger liegend → Crunch-Maschine.
    private func migrateAddAbs() {
        let key = "migration-abs-v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let swaps: [String: (id: String, inc: Double?)] = [
            "beinstrecker-maschine": ("kabelcrunches-kniend", nil),
            "beinbeuger-liegend": ("crunch-maschine", 2.5)
        ]
        for p in plans.indices {
            for e in plans[p].exercises.indices {
                if let swap = swaps[plans[p].exercises[e].exerciseId] {
                    plans[p].exercises[e].exerciseId = swap.id
                    plans[p].exercises[e].increment = swap.inc
                    plans[p].exercises[e].sets = 3
                    plans[p].exercises[e].repMin = 10
                    plans[p].exercises[e].repMax = 15
                    plans[p].exercises[e].restSeconds = 60
                }
            }
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    /// Einmalig: In jedem Plan die letzte Trizeps- und die letzte Bizepsübung nebeneinander als Supersatz
    /// (zuerst Trizeps, dann Bizeps, ohne Pause dazwischen).
    private func migrateArmSupersets() {
        let key = "migration-arm-superset-v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        for p in plans.indices {
            var ex = plans[p].exercises
            func isIso(_ pe: PlanExercise, _ m: Muscle) -> Bool {
                guard let e = exercise(pe.exerciseId) else { return false }
                return e.primary.first == m
            }
            guard let t = ex.lastIndex(where: { isIso($0, .trizeps) }),
                  let b = ex.lastIndex(where: { isIso($0, .bizeps) }),
                  !ex.contains(where: { $0.supersetWithNext == true }) else { continue }
            var tri = ex[t], bi = ex[b]
            tri.supersetWithNext = true
            bi.supersetWithNext = nil
            tri.restSeconds = max(tri.restSeconds, 90)
            bi.restSeconds = max(bi.restSeconds, 90)
            let at = min(t, b)
            ex.remove(at: max(t, b)); ex.remove(at: at)
            ex.insert(contentsOf: [tri, bi], at: min(at, ex.count))
            plans[p].exercises = ex
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    // MARK: Mein Gym

    func machine(_ id: String?) -> GymMachine? { id.flatMap { i in gym.first { $0.id == i } } }

    /// Geräte, an denen eine Übung möglich ist (direkt zugeordnete zuerst).
    func machines(for exerciseId: String) -> [GymMachine] {
        guard let ex = exercise(exerciseId) else { return [] }
        let direct = gym.filter { $0.exerciseIds.contains(exerciseId) }
        let group = gym.filter { !$0.exerciseIds.contains(exerciseId) && $0.covers(ex) }
        return direct + group
    }

    /// Gibt es die Übung in meinem Gym? (Körpergewicht und eigene Übungen zählen immer.)
    func inMyGym(_ ex: Exercise) -> Bool {
        ex.isCustom || ex.equipment == .koerpergewicht || gym.contains { $0.covers(ex) }
    }

    /// Einmalig: Passt zu einer Plan-Übung genau ein sicher erkanntes Gerät, wird es automatisch eingetragen.
    private func migrateAssignMachines() {
        let key = "migration-machines-assign-v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        assignUniqueMachines()
        UserDefaults.standard.set(true, forKey: key)
    }

    private func assignUniqueMachines() {
        for p in plans.indices {
            for e in plans[p].exercises.indices where plans[p].exercises[e].machineId == nil {
                let candidates = machines(for: plans[p].exercises[e].exerciseId).filter { !$0.unsure }
                if candidates.count == 1 { plans[p].exercises[e].machineId = candidates[0].id }
            }
        }
    }

    private func changed() {
        guard !loading, !DemoData.isEnabled else { return }
        save()
        onChange?()
        updateWidget()
    }

    /// Daten fürs Homescreen-Widget aktualisieren.
    func updateWidget() {
        guard !DemoData.isEnabled, let plan = nextPlan else { return }
        let since = Date().addingTimeInterval(-21 * 86400)
        let snap = WidgetSnapshot(nextPlan: plan.name, planIndex: planIndex(plan.id),
                                  exercises: plan.exercises.count, sets: plan.exercises.reduce(0) { $0 + $1.sets },
                                  trainingDates: logs.filter { $0.start >= since }.map(\.start),
                                  plannedWeekdays: settings.trainingDays, streakWeeks: streakWeeks,
                                  deload: isDeloadActive, updated: Date())
        SharedSnapshotStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Sicherung

    /// Backup-Datei zum Teilen (z. B. in iCloud Drive oder per AirDrop auf den Mac). Fotos sind nicht enthalten.
    func makeBackupFile() -> URL? {
        let data = AppData(plans: plans, logs: logs, customExercises: customExercises, body: body,
                           settings: settings, seeded: seeded, foods: foods, water: water, bodyScans: bodyScans, gym: gym)
        guard let encoded = try? JSONEncoder.forge.encode(data) else { return nil }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("FORGE-Backup-\(f.string(from: Date())).json")
        do { try encoded.write(to: file, options: .atomic) } catch { return nil }
        UserDefaults.standard.set(Date(), forKey: "lastBackupExport")
        return file
    }

    static var lastBackupExport: Date? { UserDefaults.standard.object(forKey: "lastBackupExport") as? Date }

    /// Backup einlesen. Vorher wird der aktuelle Stand als Sicherheitskopie abgelegt.
    func restoreBackup(from file: URL) throws -> Int {
        let access = file.startAccessingSecurityScopedResource()
        defer { if access { file.stopAccessingSecurityScopedResource() } }
        let raw = try Data(contentsOf: file)
        let decoded = try JSONDecoder.forge.decode(AppData.self, from: raw)
        if let current = try? Data(contentsOf: url) {
            try? current.write(to: url.deletingLastPathComponent()
                .appendingPathComponent("forge-data-before-restore-\(Int(Date().timeIntervalSince1970)).json"))
        }
        loading = true
        plans = decoded.plans
        logs = decoded.logs
        customExercises = decoded.customExercises
        body = decoded.body
        settings = decoded.settings
        seeded = true
        foods = decoded.foods
        water = decoded.water
        bodyScans = decoded.bodyScans
        if let g = decoded.gym { gym = g }
        loading = false
        save()
        onChange?()
        return decoded.logs.count
    }

    /// Einmal pro Tag eine automatische Kopie im App-Ordner (falls die Hauptdatei beschädigt wird).
    private func dailyAutoCopy(_ encoded: Data) {
        let key = dayKey(Date())
        guard UserDefaults.standard.string(forKey: "autoCopyDay") != key else { return }
        let copy = url.deletingLastPathComponent().appendingPathComponent("forge-data-auto.json")
        if (try? encoded.write(to: copy, options: .atomic)) != nil {
            UserDefaults.standard.set(key, forKey: "autoCopyDay")
        }
    }

    private func save() {
        let data = AppData(plans: plans, logs: logs, customExercises: customExercises, body: body,
                           settings: settings, seeded: seeded, foods: foods, water: water, bodyScans: bodyScans, gym: gym)
        if let encoded = try? JSONEncoder.forge.encode(data) {
            try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            dailyAutoCopy(encoded)
        }
    }

    // MARK: Hilfen

    func exercise(_ id: String) -> Exercise? { ExerciseLibrary.exercise(id, custom: customExercises) }
    var allExercises: [Exercise] { ExerciseLibrary.all(custom: customExercises) }

    var sortedLogs: [WorkoutLog] { logs.sorted { $0.start > $1.start } }
    var trainedToday: Bool { logs.contains { Calendar.current.isDateInToday($0.start) } }

    // MARK: Stillstand & lockere Woche

    var plateauExercises: Set<String> { Progression.plateaus(logs) }

    var isDeloadActive: Bool { (settings.deloadUntil ?? .distantPast) > Date() }

    /// Wochen am Stück mit Training seit der letzten lockeren Woche.
    var weeksSinceDeload: Int {
        let cal = AppStore.weekCalendar
        var count = 0
        var start = weekStart
        let stop = settings.lastDeloadEnd ?? .distantPast
        while start > stop {
            let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) ?? start
            let week = logs.filter { $0.start >= start && $0.start < end }
            if week.contains(where: { $0.readiness == "deload" }) { break }
            if week.isEmpty {
                // Die aktuelle Woche darf noch leer sein.
                if start != weekStart { break }
            } else {
                count += 1
            }
            start = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? start
        }
        return count
    }

    var shouldSuggestDeload: Bool {
        !isDeloadActive && weeksSinceDeload >= 6 && (settings.deloadSnoozeUntil ?? .distantPast) < Date()
    }

    func startDeload() {
        let end = Date().addingTimeInterval(7 * 86400)
        settings.deloadUntil = end
        settings.lastDeloadEnd = end
    }

    func endDeload() {
        settings.deloadUntil = nil
        settings.lastDeloadEnd = Date()
    }

    func snoozeDeload() { settings.deloadSnoozeUntil = Date().addingTimeInterval(7 * 86400) }

    /// Notiz einer Übung im Plan ändern (z. B. Sitzhöhe), direkt aus dem Training.
    func setNote(_ note: String, exerciseId: String, planId: UUID?) {
        guard let p = plans.firstIndex(where: { $0.id == planId }),
              let e = plans[p].exercises.firstIndex(where: { $0.exerciseId == exerciseId }) else { return }
        plans[p].exercises[e].note = note
    }

    /// Erinnerungen neu planen (z. B. nach einem Training, damit heute keine mehr kommt).
    func refreshReminders() { Reminders.apply(settings, trainedToday: trainedToday) }
    var lastSets: [String: [LoggedSet]] { Progression.lastSetsByExercise(logs) }
    var lastFeelings: [String: String] { Progression.lastFeelingByExercise(logs) }

    func setHeart(avg: Double?, max: Double?, kcal: Double?, for logId: UUID) {
        guard let i = logs.firstIndex(where: { $0.id == logId }) else { return }
        logs[i].avgHeartRate = avg
        logs[i].maxHeartRate = max
        logs[i].activeEnergy = kcal
    }

    func setFeeling(_ feeling: String, for logId: UUID) {
        if let i = logs.firstIndex(where: { $0.id == logId }) { logs[i].feeling = feeling }
    }

    func addLog(_ log: WorkoutLog) {
        guard !logs.contains(where: { $0.id == log.id }) else { return }
        logs.append(log)
    }

    func deleteLog(_ log: WorkoutLog) { logs.removeAll { $0.id == log.id } }

    var latestWeight: Double? {
        body.sorted { $0.date > $1.date }.first(where: { $0.weight != nil })?.weight
    }

    // MARK: Plan-Reihenfolge & Woche

    func planIndex(_ id: UUID?) -> Int { plans.firstIndex { $0.id == id } ?? 0 }

    /// Nächster Plan in der Reihenfolge A → B → C → A … (nach dem zuletzt trainierten Plan).
    var nextPlan: WorkoutPlan? {
        guard !plans.isEmpty else { return nil }
        guard let last = sortedLogs.first(where: { log in plans.contains { $0.id == log.planId } }),
              let i = plans.firstIndex(where: { $0.id == last.planId }) else { return plans.first }
        return plans[(i + 1) % plans.count]
    }

    /// Woche beginnt immer am Montag (unabhängig von der Region-Einstellung).
    static var weekCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }

    var weekStart: Date {
        let c = AppStore.weekCalendar
        return c.dateInterval(of: .weekOfYear, for: Date())?.start ?? c.startOfDay(for: Date())
    }
    var weekLogs: [WorkoutLog] { logs.filter { $0.start >= weekStart } }

    /// Für jeden Wochentag (Mo–So) die Plan-Farbindizes der Trainings an diesem Tag.
    var weekDays: [(date: Date, planIndices: [Int])] {
        let cal = AppStore.weekCalendar
        return (0..<7).map { offset in
            let day = cal.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
            let indices = logs.filter { cal.isDate($0.start, inSameDayAs: day) }.map { planIndex($0.planId) }
            return (day, indices)
        }
    }

    /// Anzahl Wochen am Stück mit mindestens einem Training (aktuelle Woche zählt, wenn schon trainiert).
    var streakWeeks: Int {
        let cal = AppStore.weekCalendar
        var count = 0
        var start = weekStart
        if !logs.contains(where: { $0.start >= start }) {
            start = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? start
        }
        while true {
            let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) ?? start
            guard logs.contains(where: { $0.start >= start && $0.start < end }) else { break }
            count += 1
            start = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? start
        }
        return count
    }

    /// Sätze pro Muskel und Woche, wenn jeder Plan einmal pro Woche gemacht wird.
    var plannedSetsPerMuscle: [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for plan in plans {
            for pe in plan.exercises {
                guard let ex = exercise(pe.exerciseId) else { continue }
                let n = Double(pe.sets)
                for m in ex.primary { result[m, default: 0] += n }
                for m in ex.secondary { result[m, default: 0] += n * 0.5 }
            }
        }
        return result
    }

    func watchContext() -> WatchContext {
        WatchContext(plans: plans, customExercises: customExercises, lastSets: lastSets, sentAt: Date())
    }

    /// Verlauf einer Übung: pro Training bestes e1RM und schwerstes Gewicht.
    func history(for exerciseId: String) -> [(date: Date, e1rm: Double, maxWeight: Double, sets: [LoggedSet])] {
        sortedLogs.reversed().compactMap { log in
            guard let le = log.exercises.first(where: { $0.exerciseId == exerciseId }), !le.workSets.isEmpty else { return nil }
            let best = le.workSets.map { Progression.e1RM(weight: $0.weight, reps: $0.reps) }.max() ?? 0
            let maxW = le.workSets.map(\.weight).max() ?? 0
            return (log.start, best, maxW, le.workSets)
        }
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
