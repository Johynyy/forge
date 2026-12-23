import Foundation
import SwiftUI
import WidgetKit

/// Alle Daten der App. Gespeichert als JSON-Datei auf dem iPhone.
final class AppStore: ObservableObject {
    @Published var plans: [WorkoutPlan] = [] { didSet { changed() } }
    @Published var logs: [WorkoutLog] = [] { didSet { derivedCache = nil; changed() } }
    @Published var customExercises: [Exercise] = [] { didSet { changed() } }
    @Published var body: [BodyEntry] = [] { didSet { changed() } }
    @Published var settings = AppSettings() { didSet { changed() } }
    @Published var foods: [FoodEntry] = [] { didSet { changed() } }
    @Published var water: [String: Int] = [:] { didSet { changed() } }
    @Published var bodyScans: [BodyScan] = [] { didSet { changed() } }

    /// Angefangenes, noch nicht gespeichertes Training. Überlebt auch, wenn iOS die App beendet.
    private(set) var activeWorkout: WorkoutSessionModel.Snapshot?
    /// Letztes Speichern hat nicht geklappt (z. B. Speicher voll).
    @Published private(set) var saveFailed = false

    /// Wird nach jeder Änderung aufgerufen (Abgleich mit der Uhr).
    var onChange: (() -> Void)?

    /// Erst nach dem Laden wird gespeichert. Vorher darf niemand etwas eintragen, es ginge beim Laden verloren.
    private(set) var ready = false
    private var planVersion = AppData.currentPlanVersion
    private var pendingSave: DispatchWorkItem?
    private let disk = DispatchQueue(label: "forge.storage", qos: .userInitiated)
    private var derivedCache: Derived?

    init() {
        if DemoData.isEnabled {
            apply(DemoData.make())
            activeWorkout = DemoData.unfinishedWorkout(plans: plans)
            return
        }
        load()
    }

    /// Liest die gespeicherten Daten. Ist die Datei zwar da, aber gerade gesperrt (iPhone nach einem Neustart noch nie
    /// entsperrt), wird nichts geladen und vor allem nichts überschrieben. Beim nächsten Öffnen wird es neu versucht.
    func load() {
        guard !ready, !DemoData.isEnabled else { return }
        var raw = try? Data(contentsOf: Storage.main)
        if raw == nil && FileManager.default.fileExists(atPath: Storage.main.path) { return }
        var data = AppData()
        if let found = raw {
            if let decoded = try? JSONDecoder.forge.decode(AppData.self, from: found) {
                data = decoded
            } else {
                // Datei nicht lesbar: zuerst sichern, dann die neueste Kopie nehmen.
                let copy = Storage.folder.appendingPathComponent("forge-data-backup-\(Int(Date().timeIntervalSince1970)).json")
                try? Storage.write(found, to: copy)
                raw = nil // Sonst käme die kaputte Datei in die Sicherung vor dem neuen Plan.
                data = Storage.newestReadable() ?? data
            }
        }
        if !data.seeded {
            data.adoptCurrentPlan()
        } else if data.planVersion < AppData.currentPlanVersion {
            // Erst sichern, dann umstellen. Klappt die Sicherung nicht, bleibt alles beim Alten bis zum nächsten Start.
            let before = raw ?? (try? JSONEncoder.forge.encode(data))
            if let before, Storage.secureBeforeNewPlan(before) { data.adoptCurrentPlan() }
        }
        // Kam schon etwas an, bevor die Datei lesbar war (z. B. ein Training von der Uhr nach einem Neustart), bleibt es dabei.
        data.logs += logs.filter { early in !data.logs.contains { $0.id == early.id } }
        data.foods += foods.filter { early in !data.foods.contains { $0.id == early.id } }
        apply(data)
        if let saved = try? Data(contentsOf: Storage.activeWorkout) {
            activeWorkout = try? JSONDecoder.forge.decode(WorkoutSessionModel.Snapshot.self, from: saved)
        }
        ready = true
        saveNow()
    }

    private func apply(_ d: AppData) {
        plans = d.plans
        logs = d.logs
        customExercises = d.customExercises
        body = d.body
        settings = d.settings
        foods = d.foods
        water = d.water
        bodyScans = d.bodyScans
        planVersion = d.planVersion
    }

    private var data: AppData {
        var d = AppData()
        d.plans = plans; d.logs = logs; d.customExercises = customExercises; d.body = body
        d.settings = settings; d.foods = foods; d.water = water; d.bodyScans = bodyScans
        d.seeded = true
        d.planVersion = planVersion
        return d
    }

    // MARK: Speichern

    /// Mehrere Änderungen kurz nacheinander (z. B. +/− tippen) werden zu einem Speichern zusammengefasst.
    private func changed() {
        guard ready else { return }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.pendingSave = nil
            self?.saveNow()
            self?.onChange?()
            self?.updateWidget()
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func saveNow() {
        let snapshot = data
        disk.async { [weak self] in
            let encoded = try? JSONEncoder.forge.encode(snapshot)
            let failed = encoded.map { (try? Storage.write($0, to: Storage.main)) == nil } ?? true
            if let encoded { Storage.dailyCopy(encoded, workouts: snapshot.logs.count) }
            DispatchQueue.main.async { [weak self] in
                if let self, self.saveFailed != failed { self.saveFailed = failed }
            }
        }
    }

    /// Sofort und vollständig speichern (nach einem Training und wenn die App in den Hintergrund geht).
    func flush() {
        guard ready else { return }
        if let work = pendingSave {
            work.cancel()
            pendingSave = nil
            saveNow()
            onChange?()
            updateWidget()
        }
        disk.sync {}
    }

    /// Daten fürs Homescreen-Widget aktualisieren.
    func updateWidget() {
        guard !DemoData.isEnabled, let plan = nextPlan else { return }
        let since = Date().addingTimeInterval(-21 * 86400)
        let snap = WidgetSnapshot(nextPlan: plan.name, planIndex: planIndex(plan.id),
                                  exercises: plan.exercises.count, sets: plan.setCount,
                                  trainingDates: logs.filter { $0.start >= since }.map(\.start),
                                  plannedWeekdays: settings.trainingDays, streakWeeks: streakWeeks,
                                  deload: isDeloadActive, updated: Date())
        SharedSnapshotStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Laufendes Training

    func keepActiveWorkout(_ snapshot: WorkoutSessionModel.Snapshot?) {
        // Nur melden, wenn ein Training dazukommt oder wegfällt, sonst würde jeder Satz alle Bildschirme neu zeichnen.
        if (snapshot == nil) != (activeWorkout == nil) { objectWillChange.send() }
        activeWorkout = snapshot
        guard ready else { return }
        disk.async {
            if let snapshot, let encoded = try? JSONEncoder.forge.encode(snapshot) {
                try? Storage.write(encoded, to: Storage.activeWorkout)
            } else {
                try? FileManager.default.removeItem(at: Storage.activeWorkout)
            }
        }
    }

    /// Nicht beendetes Training so speichern, wie es liegen geblieben ist.
    func saveUnfinishedWorkout() -> WorkoutLog? {
        guard let snapshot = activeWorkout else { return nil }
        let model = WorkoutSessionModel(snapshot: snapshot)
        let log = model.makeLog(end: model.lastActivity, avgHR: nil, maxHR: nil, energy: nil, source: "phone")
        keepActiveWorkout(nil)
        guard !log.exercises.isEmpty else { return nil }
        addLog(log)
        return log
    }

    // MARK: Sicherung

    /// Backup-Datei zum Teilen (z. B. in iCloud Drive oder per AirDrop auf den Mac). Fotos sind nicht enthalten.
    func makeBackupFile() -> URL? {
        guard let encoded = try? JSONEncoder.forge.encode(data) else { return nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("FORGE-Backup-\(dayKey(Date())).json")
        do { try encoded.write(to: file, options: .atomic) } catch { return nil }
        UserDefaults.standard.set(Date(), forKey: "lastBackupExport")
        return file
    }

    static var lastBackupExport: Date? { UserDefaults.standard.object(forKey: "lastBackupExport") as? Date }

    /// Backup einlesen. Vorher wird der aktuelle Stand als Sicherheitskopie abgelegt.
    /// Ist das Backup älter als der aktuelle Plan, bleibt der aktuelle Plan stehen.
    /// - Returns: Text für die Meldung.
    func restoreBackup(from file: URL) throws -> String {
        let access = file.startAccessingSecurityScopedResource()
        defer { if access { file.stopAccessingSecurityScopedResource() } }
        var restored = try JSONDecoder.forge.decode(AppData.self, from: Data(contentsOf: file))
        flush()
        if let current = try? Data(contentsOf: Storage.main) {
            try Storage.write(current, to: Storage.folder
                .appendingPathComponent("forge-data-before-restore-\(Int(Date().timeIntervalSince1970)).json"))
        }
        let older = restored.planVersion < AppData.currentPlanVersion
        if older {
            restored.plans = plans
            restored.settings.trainingDays = settings.trainingDays
            restored.planVersion = planVersion
        }
        ready = false
        apply(restored)
        Storage.renewDailyCopy()
        ready = true
        saveNow()
        disk.sync {}
        onChange?()
        updateWidget()
        return "\(restored.logs.count) Trainings geladen."
            + (older ? " Dein aktueller Trainingsplan ist geblieben, weil das Backup älter ist als der Plan." : "")
    }

    // MARK: Übungen

    func exercise(_ id: String) -> Exercise? { ExerciseLibrary.exercise(id, custom: customExercises) }
    func exerciseName(_ id: String) -> String { exercise(id)?.name ?? id }
    var allExercises: [Exercise] { ExerciseLibrary.all(custom: customExercises) }

    /// Notiz einer Übung ändern (z. B. Sitzhöhe). Gilt in allen Plänen mit dieser Übung, weil es dasselbe Gerät ist.
    func setNote(_ note: String, exerciseId: String) {
        var new = plans
        for p in new.indices {
            for e in new[p].exercises.indices where new[p].exercises[e].exerciseId == exerciseId {
                new[p].exercises[e].note = note
            }
        }
        if new != plans { plans = new }
    }

    // MARK: Aus dem Verlauf berechnet (wird nur neu gerechnet, wenn sich die Trainings ändern)

    struct HistoryPoint: Identifiable {
        let id: UUID
        let date: Date
        /// Geschätztes Maximum für 1 Wiederholung.
        let e1rm: Double
        let maxWeight: Double
        let sets: [LoggedSet]
        /// Satz mit dem höchsten geschätzten Maximum.
        let best: LoggedSet
    }

    private struct Derived {
        var sorted: [WorkoutLog]
        var last: [String: LoggedExercise]
        var feelings: [String: String]
        var plateaus: Set<String>
        var history: [String: [HistoryPoint]]
    }

    private var derived: Derived {
        if let derivedCache { return derivedCache }
        let sorted = logs.sorted { $0.start > $1.start }
        var history: [String: [HistoryPoint]] = [:]
        for log in sorted.reversed() {
            var seen = Set<String>()
            for le in log.exercises {
                let work = le.workSets
                guard !work.isEmpty, seen.insert(le.exerciseId).inserted else { continue }
                func rm(_ s: LoggedSet) -> Double { Progression.e1RM(weight: s.weight, reps: s.reps) }
                let best = work.max { rm($0) < rm($1) } ?? work[0]
                history[le.exerciseId, default: []].append(
                    HistoryPoint(id: log.id, date: log.start, e1rm: rm(best), maxWeight: work.map(\.weight).max() ?? 0,
                                 sets: work, best: best))
            }
        }
        let d = Derived(sorted: sorted, last: Progression.lastByExercise(logs), feelings: Progression.lastFeelingByExercise(logs),
                        plateaus: Progression.plateaus(logs), history: history)
        derivedCache = d
        return d
    }

    /// Neueste zuerst.
    var sortedLogs: [WorkoutLog] { derived.sorted }
    var lastByExercise: [String: LoggedExercise] { derived.last }
    var lastFeelings: [String: String] { derived.feelings }
    var plateauExercises: Set<String> { derived.plateaus }
    /// Verlauf einer Übung, ältestes Training zuerst.
    func history(for exerciseId: String) -> [HistoryPoint] { derived.history[exerciseId] ?? [] }
    var trainedExerciseIds: [String] { Array(derived.history.keys) }

    var trainedToday: Bool { logs.contains { Calendar.current.isDateInToday($0.start) } }

    /// Gewichtsvorschlag fürs nächste Mal.
    func suggestion(for pe: PlanExercise) -> SetSuggestion? {
        Progression.suggest(planExercise: pe, exercise: exercise(pe.exerciseId), last: derived.last[pe.exerciseId],
                            feeling: derived.feelings[pe.exerciseId])
    }

    struct Record: Identifiable {
        let exerciseId: String
        let date: Date
        let set: LoggedSet
        /// Um wie viel das geschätzte Maximum gestiegen ist.
        let gain: Double
        var id: String { "\(exerciseId)-\(date.timeIntervalSince1970)" }
    }

    /// Neue persönliche Bestwerte seit einem Datum, neueste zuerst.
    func records(since: Date) -> [Record] {
        var result: [Record] = []
        for (id, points) in derived.history {
            var best = 0.0
            for p in points {
                if best > 0 && p.e1rm > best && p.date >= since {
                    result.append(Record(exerciseId: id, date: p.date, set: p.best, gain: p.e1rm - best))
                }
                best = max(best, p.e1rm)
            }
        }
        return result.sorted { $0.date == $1.date ? $0.exerciseId < $1.exerciseId : $0.date > $1.date }
    }

    struct Increase: Identifiable {
        let exerciseId: String
        let from: Double
        let to: Double
        var id: String { exerciseId }
    }

    /// Übungen, bei denen es nach diesem Training mehr Gewicht gibt.
    func increases(after log: WorkoutLog) -> [Increase] {
        guard !Progression.isReduced(log), let plan = plans.first(where: { $0.id == log.planId }) else { return [] }
        return log.exercises.compactMap { le in
            guard let pe = plan.exercises.first(where: { $0.exerciseId == le.exerciseId }),
                  let s = Progression.suggest(planExercise: pe, exercise: exercise(pe.exerciseId), last: le, feeling: log.feeling),
                  s.increased else { return nil }
            return Increase(exerciseId: le.exerciseId, from: le.workSets.map(\.weight).min() ?? 0, to: s.weight)
        }
    }

    // MARK: Trainings

    func addLog(_ log: WorkoutLog) {
        guard !logs.contains(where: { $0.id == log.id }) else { return }
        logs.append(log)
        flush()
    }

    func deleteLog(_ log: WorkoutLog) { logs.removeAll { $0.id == log.id } }

    func setHeart(avg: Double?, max: Double?, kcal: Double?, for logId: UUID) {
        guard let i = logs.firstIndex(where: { $0.id == logId }) else { return }
        var log = logs[i]
        log.avgHeartRate = avg
        log.maxHeartRate = max
        log.activeEnergy = kcal
        logs[i] = log
    }

    func setFeeling(_ feeling: String, for logId: UUID) {
        if let i = logs.firstIndex(where: { $0.id == logId }) { logs[i].feeling = feeling }
    }

    var latestWeight: Double? {
        body.filter { $0.weight != nil }.max { $0.date < $1.date }?.weight
    }

    /// Erinnerungen neu planen (z. B. nach einem Training, damit heute keine mehr kommt).
    func refreshReminders() { Reminders.apply(settings, trainedToday: trainedToday) }

    // MARK: Lockere Woche

    var isDeloadActive: Bool { (settings.deloadUntil ?? .distantPast) > Date() }

    /// Wochen am Stück mit Training seit der letzten lockeren Woche.
    var weeksSinceDeload: Int {
        let cal = AppStore.weekCalendar
        var count = 0
        var start = weekStart
        let stop = settings.lastDeloadEnd ?? .distantPast
        while start > stop {
            let week = logs(inWeekFrom: start)
            if week.contains(where: { $0.readiness == "deload" }) { break }
            if week.isEmpty {
                // Die aktuelle Woche darf noch leer sein.
                if start != weekStart { break }
            } else {
                count += 1
            }
            start = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? .distantPast
        }
        return count
    }

    var shouldSuggestDeload: Bool {
        !isDeloadActive && weeksSinceDeload >= 6 && (settings.deloadSnoozeUntil ?? .distantPast) < Date()
    }

    func startDeload() {
        let end = Date().addingTimeInterval(7 * 86400)
        var s = settings
        s.deloadUntil = end
        s.lastDeloadEnd = end
        settings = s
    }

    func endDeload() {
        var s = settings
        s.deloadUntil = nil
        s.lastDeloadEnd = Date()
        settings = s
    }

    func snoozeDeload() { settings.deloadSnoozeUntil = Date().addingTimeInterval(7 * 86400) }

    // MARK: Plan-Reihenfolge & Woche

    func planIndex(_ id: UUID?) -> Int { plans.firstIndex { $0.id == id } ?? 0 }

    /// Nächster Plan in der Reihenfolge A → B → C → A … (nach dem zuletzt trainierten Plan).
    /// Ein verpasster Tag verschiebt die Reihenfolge nur, es wird nie ein Buchstabe übersprungen.
    var nextPlan: WorkoutPlan? {
        for log in sortedLogs {
            if let i = plans.firstIndex(where: { $0.id == log.planId }) { return plans[(i + 1) % plans.count] }
        }
        return plans.first
    }

    /// Nächster Trainingstag: heute, solange noch nicht trainiert wurde, sonst der nächste gewählte Wochentag.
    var nextTrainingDate: Date? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return ((trainedToday ? 1 : 0)...7).lazy
            .compactMap { cal.date(byAdding: .day, value: $0, to: today) }
            .first { settings.trainingDays.contains(cal.component(.weekday, from: $0)) }
    }

    /// „Heute“, „Morgen“ oder „Mittwoch“.
    var nextTrainingLabel: String {
        guard let date = nextTrainingDate else { return "Als Nächstes" }
        if Calendar.current.isDateInToday(date) { return "Heute" }
        if Calendar.current.isDateInTomorrow(date) { return "Morgen" }
        return Fmt.weekdayLong[Calendar.current.component(.weekday, from: date)]
    }

    /// Geplante Trainings pro Woche (mindestens 1).
    var weeklyGoal: Int { max(1, settings.trainingDays.count) }

    /// Woche beginnt immer am Montag (unabhängig von der Region-Einstellung).
    static let weekCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }()

    var weekStart: Date {
        let c = AppStore.weekCalendar
        return c.dateInterval(of: .weekOfYear, for: Date())?.start ?? c.startOfDay(for: Date())
    }

    private func logs(inWeekFrom start: Date) -> [WorkoutLog] {
        let end = AppStore.weekCalendar.date(byAdding: .weekOfYear, value: 1, to: start) ?? start
        return logs.filter { $0.start >= start && $0.start < end }
    }

    var weekLogs: [WorkoutLog] { logs(inWeekFrom: weekStart) }

    struct WeekDay: Identifiable {
        let date: Date
        /// Buchstaben der Trainings an diesem Tag („A“, „B“, „C“).
        let letters: [String]
        let planned: Bool
        var id: Date { date }
    }

    /// Montag bis Sonntag der aktuellen Woche.
    var weekDays: [WeekDay] {
        let cal = AppStore.weekCalendar
        let start = weekStart, week = weekLogs
        return (0..<7).map { offset in
            let day = cal.date(byAdding: .day, value: offset, to: start) ?? start
            return WeekDay(date: day, letters: week.filter { cal.isDate($0.start, inSameDayAs: day) }.map(\.letter),
                           planned: settings.trainingDays.contains(cal.component(.weekday, from: day)))
        }
    }

    /// Anzahl Wochen am Stück mit mindestens einem Training (aktuelle Woche zählt, wenn schon trainiert).
    var streakWeeks: Int {
        let cal = AppStore.weekCalendar
        let weeks = Set(logs.compactMap { cal.dateInterval(of: .weekOfYear, for: $0.start)?.start })
        var start = weekStart
        if !weeks.contains(start) { start = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? start }
        var count = 0
        while weeks.contains(start) {
            count += 1
            guard let previous = cal.date(byAdding: .weekOfYear, value: -1, to: start) else { break }
            start = previous
        }
        return count
    }

    /// Sätze pro Muskel und Woche, wenn jeder Plan einmal pro Woche gemacht wird.
    var plannedSetsPerMuscle: [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for pe in plans.flatMap(\.exercises) {
            guard let ex = exercise(pe.exerciseId) else { continue }
            for m in ex.primary { result[m, default: 0] += Double(pe.sets) }
            for m in ex.secondary { result[m, default: 0] += Double(pe.sets) * 0.5 }
        }
        return result
    }

    func watchContext() -> WatchContext {
        WatchContext(plans: plans, customExercises: customExercises, lastSets: lastByExercise, sentAt: Date())
    }
}
