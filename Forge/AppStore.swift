import Foundation
import SwiftUI

struct AppSettings: Codable, Hashable {
    var defaultRest: Int = 120
    var heightCm: Double? = nil
    var birthYear: Int? = nil
    var trainingReminder = false
}

private struct AppData: Codable {
    var plans: [WorkoutPlan] = []
    var logs: [WorkoutLog] = []
    var customExercises: [Exercise] = []
    var body: [BodyEntry] = []
    var settings = AppSettings()
    var seeded = false
}

/// Alle Daten der App. Gespeichert als JSON-Datei auf dem iPhone.
final class AppStore: ObservableObject {
    @Published var plans: [WorkoutPlan] = [] { didSet { changed() } }
    @Published var logs: [WorkoutLog] = [] { didSet { changed() } }
    @Published var customExercises: [Exercise] = [] { didSet { changed() } }
    @Published var body: [BodyEntry] = [] { didSet { changed() } }
    @Published var settings = AppSettings() { didSet { changed() } }

    var onChange: (() -> Void)?
    private var loading = true
    private var seeded = false

    private let url: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("forge-data.json")
    }()

    init() {
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder.forge.decode(AppData.self, from: data) {
            plans = decoded.plans
            logs = decoded.logs
            customExercises = decoded.customExercises
            body = decoded.body
            settings = decoded.settings
            seeded = decoded.seeded
        }
        if !seeded {
            plans = SamplePlans.all
            seeded = true
        }
        loading = false
        save()
    }

    private func changed() {
        guard !loading else { return }
        save()
        onChange?()
    }

    private func save() {
        let data = AppData(plans: plans, logs: logs, customExercises: customExercises, body: body, settings: settings, seeded: seeded)
        if let encoded = try? JSONEncoder.forge.encode(data) {
            try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    // MARK: Hilfen

    func exercise(_ id: String) -> Exercise? { ExerciseLibrary.exercise(id, custom: customExercises) }
    var allExercises: [Exercise] { ExerciseLibrary.all(custom: customExercises) }

    var sortedLogs: [WorkoutLog] { logs.sorted { $0.start > $1.start } }
    var lastSets: [String: [LoggedSet]] { Progression.lastSetsByExercise(logs) }

    func addLog(_ log: WorkoutLog) {
        guard !logs.contains(where: { $0.id == log.id }) else { return }
        logs.append(log)
    }

    func deleteLog(_ log: WorkoutLog) { logs.removeAll { $0.id == log.id } }

    var latestWeight: Double? {
        body.sorted { $0.date > $1.date }.first(where: { $0.weight != nil })?.weight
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
