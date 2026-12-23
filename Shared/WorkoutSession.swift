import Foundation
import Combine

struct DraftSet: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: SetType
    var weight: Double
    var reps: Int
    var rir: Int? = nil
    var done = false
}

struct DraftExercise: Identifiable, Codable, Hashable {
    var id = UUID()
    var exerciseId: String
    var name: String
    var restSeconds: Int
    var repMin: Int
    var repMax: Int
    var increment: Double
    var suggestionNote: String?
    var sets: [DraftSet]
    /// Supersatz mit der nächsten Übung (ohne Pause dazwischen).
    var supersetWithNext: Bool? = nil
    /// Notiz aus dem Plan, z. B. Sitzhöhe.
    var note: String? = nil
    /// Seit 3 Trainings kein Fortschritt.
    var plateau: Bool? = nil
    /// „Worauf achten“ aus dem Plan.
    var cue: String? = nil
    var videoURL: String? = nil
    var videoSource: String? = nil
    /// Kürzeste Pause bei einem Bereich (z. B. 90 bei „90–120 s“).
    var restMin: Int? = nil
    var perSide: Bool? = nil
    /// Sätze vom letzten Mal als Text, z. B. „50 kg × 12, 12, 11“.
    var lastTime: String? = nil

    var repText: String { "\(repMin)–\(repMax)\(perSide == true ? " pro Seite" : "")" }
    var restText: String { Fmt.rest(restSeconds, min: restMin) }
    var doneCount: Int { sets.filter(\.done).count }
    var isDone: Bool { sets.allSatisfy(\.done) }
}

/// Laufendes Training. Wird auf Handy und Uhr gleich verwendet.
final class WorkoutSessionModel: ObservableObject {
    let planId: UUID?
    let planName: String
    let start: Date
    /// Letzter abgeschlossener Satz. Wird ein Training später fertig gespeichert, zählt diese Zeit als Ende.
    private(set) var lastActivity: Date

    @Published var exercises: [DraftExercise]
    @Published var currentExercise = 0
    @Published var currentSet = 0
    @Published var restEnd: Date?
    /// Ab hier darfst du weitermachen (Untergrenze der Pause, z. B. nach 90 von 120 Sekunden).
    @Published var restReady: Date?
    @Published var restTotal: Int = 0

    /// Tagesform ("top", "normal", "leicht").
    @Published var readiness: String?

    /// Lockere Woche (Deload) aktiv.
    @Published var isDeload = false

    init(plan: WorkoutPlan, custom: [Exercise], last: [String: LoggedExercise], feelings: [String: String] = [:],
         plateaus: Set<String> = [], deload: Bool = false) {
        planId = plan.id
        planName = plan.name
        start = Date()
        lastActivity = start
        exercises = plan.exercises.map { pe in
            let ex = ExerciseLibrary.exercise(pe.exerciseId, custom: custom)
            let inc = pe.increment ?? ex?.equipment.defaultIncrement ?? 2.5
            let suggestion = Progression.suggest(planExercise: pe, exercise: ex, last: last[pe.exerciseId],
                                                 feeling: feelings[pe.exerciseId])
            let workWeight = suggestion?.weight ?? 0
            let workReps = suggestion?.reps ?? pe.repMin
            var sets: [DraftSet] = Progression.warmups(count: pe.warmupSets, workWeight: workWeight, increment: inc)
                .map { DraftSet(type: .warmup, weight: $0.weight, reps: $0.reps) }
            if pe.warmupSets > 0 && sets.isEmpty {
                sets = (0..<pe.warmupSets).map { _ in DraftSet(type: .warmup, weight: 0, reps: 10) }
            }
            sets += (0..<max(1, pe.sets)).map { _ in DraftSet(type: .normal, weight: workWeight, reps: workReps) }
            var note: String?
            if let s = suggestion { note = s.increased ? "Mehr Gewicht" : "Ziel \(s.reps) Wdh." }
            let stalled = plateaus.contains(pe.exerciseId) && suggestion?.increased != true
            let planNote = pe.note.trimmingCharacters(in: .whitespacesAndNewlines)
            let before = last[pe.exerciseId].map { Fmt.sets($0.workSets) }
            return DraftExercise(exerciseId: pe.exerciseId, name: ex?.name ?? pe.exerciseId,
                                 restSeconds: pe.restSeconds, repMin: pe.repMin, repMax: pe.repMax,
                                 increment: inc, suggestionNote: stalled ? "Stillstand" : note, sets: sets,
                                 supersetWithNext: pe.supersetWithNext == true ? true : nil,
                                 note: planNote.isEmpty ? nil : planNote,
                                 plateau: stalled ? true : nil,
                                 cue: pe.cue, videoURL: pe.videoURL, videoSource: pe.videoSource,
                                 restMin: pe.restMin, perSide: pe.perSide, lastTime: before)
        }
        // Letzte Übung kann keinen Supersatz mit einer „nächsten“ haben.
        if let last = exercises.indices.last { exercises[last].supersetWithNext = nil }
        if deload { applyDeload() }
    }

    // MARK: Zwischenspeichern (falls iOS die App während des Trainings beendet)

    struct Snapshot: Codable {
        var planId: UUID?
        var planName: String
        var start: Date
        var lastActivity: Date
        var exercises: [DraftExercise]
        var currentExercise: Int
        var currentSet: Int
        var restEnd: Date?
        var restReady: Date?
        var restTotal: Int
        var readiness: String?
        var isDeload: Bool

        var doneSets: Int { exercises.reduce(0) { $0 + $1.doneCount } }
        var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    }

    var snapshot: Snapshot {
        Snapshot(planId: planId, planName: planName, start: start, lastActivity: lastActivity, exercises: exercises,
                 currentExercise: currentExercise, currentSet: currentSet, restEnd: restEnd, restReady: restReady,
                 restTotal: restTotal, readiness: readiness, isDeload: isDeload)
    }

    init(snapshot s: Snapshot) {
        planId = s.planId
        planName = s.planName
        start = s.start
        lastActivity = s.lastActivity
        exercises = s.exercises
        currentExercise = s.exercises.indices.contains(s.currentExercise) ? s.currentExercise : 0
        currentSet = s.currentSet
        restTotal = s.restTotal
        readiness = s.readiness
        isDeload = s.isDeload
        if let end = s.restEnd, end > Date() { restEnd = end; restReady = s.restReady }
        if currentDraftSet == nil { moveToNextOpen() }
    }

    /// Lockere Woche: Gewicht −10 % und etwa halb so viele Arbeitssätze (mind. 1).
    func applyDeload() {
        for e in exercises.indices {
            let inc = max(exercises[e].increment, 0.5)
            for s in exercises[e].sets.indices where !exercises[e].sets[s].done {
                exercises[e].sets[s].weight = max(0, (exercises[e].sets[s].weight * 0.9 / inc).rounded() * inc)
            }
            let normals = exercises[e].sets.indices.filter { exercises[e].sets[$0].type == .normal && !exercises[e].sets[$0].done }
            let keep = max(1, (normals.count + 1) / 2)
            for idx in normals.dropFirst(keep).reversed() { exercises[e].sets.remove(at: idx) }
            exercises[e].suggestionNote = "Lockere Woche"
            exercises[e].plateau = nil
        }
        isDeload = true
        readiness = "deload"
        moveToNextOpen()
    }

    /// Bei Stillstand: Gewicht dieser Übung heute −10 % und wieder hocharbeiten.
    func resetAfterPlateau(_ e: Int) {
        guard exercises.indices.contains(e) else { return }
        let inc = max(exercises[e].increment, 0.5)
        for s in exercises[e].sets.indices where !exercises[e].sets[s].done && exercises[e].sets[s].type == .normal {
            exercises[e].sets[s].weight = max(0, (exercises[e].sets[s].weight * 0.9 / inc).rounded() * inc)
            exercises[e].sets[s].reps = exercises[e].repMax
        }
        exercises[e].plateau = nil
        exercises[e].suggestionNote = "Neu aufbauen: −10 %"
    }

    /// Gewicht ändern. Die folgenden offenen Sätze mit demselben Gewicht ziehen mit,
    /// damit man es pro Übung nur einmal einstellen muss.
    func setWeight(_ weight: Double, exercise e: Int, set s: Int) {
        guard exercises.indices.contains(e), exercises[e].sets.indices.contains(s) else { return }
        let new = max(0, weight), old = exercises[e].sets[s]
        guard new != old.weight else { return }
        for i in exercises[e].sets.indices where i >= s {
            let set = exercises[e].sets[i]
            if i == s || (!old.done && !set.done && set.type == old.type && set.weight == old.weight) {
                exercises[e].sets[i].weight = new
            }
        }
    }

    func setReps(_ reps: Int, exercise e: Int, set s: Int) {
        guard exercises.indices.contains(e), exercises[e].sets.indices.contains(s) else { return }
        exercises[e].sets[s].reps = min(999, max(0, reps))
    }

    /// Alle Übungen im selben Supersatz wie e (in Reihenfolge). Ohne Supersatz nur [e].
    func supersetGroup(of e: Int) -> [Int] {
        guard exercises.indices.contains(e) else { return [] }
        var start = e
        while start > 0 && exercises[start - 1].supersetWithNext == true { start -= 1 }
        var end = e
        while end < exercises.count - 1 && exercises[end].supersetWithNext == true { end += 1 }
        return Array(start...end)
    }

    /// Partner-Übungen im Supersatz (ohne e selbst), für die Anzeige.
    func supersetPartners(of e: Int) -> [DraftExercise] {
        supersetGroup(of: e).filter { $0 != e }.map { exercises[$0] }
    }

    /// Leichter Tag: Gewichte −10 % (gerundet) und ein Arbeitssatz weniger pro Übung (mind. 2 bleiben).
    func applyEasyDay() {
        for e in exercises.indices {
            let inc = max(exercises[e].increment, 0.5)
            for s in exercises[e].sets.indices where !exercises[e].sets[s].done {
                let w = exercises[e].sets[s].weight
                exercises[e].sets[s].weight = max(0, (w * 0.9 / inc).rounded() * inc)
            }
            let normals = exercises[e].sets.indices.filter { exercises[e].sets[$0].type == .normal && !exercises[e].sets[$0].done }
            if normals.count > 2, let last = normals.last { exercises[e].sets.remove(at: last) }
            exercises[e].suggestionNote = "Leichter Tag"
        }
        readiness = "leicht"
        moveToNextOpen()
    }

    var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    var doneSets: Int { exercises.reduce(0) { $0 + $1.doneCount } }
    var isFinished: Bool { !exercises.isEmpty && exercises.allSatisfy(\.isDone) }

    var current: DraftExercise? { exercises.indices.contains(currentExercise) ? exercises[currentExercise] : nil }
    var currentDraftSet: DraftSet? {
        guard let ex = current, ex.sets.indices.contains(currentSet) else { return nil }
        return ex.sets[currentSet]
    }

    /// Übung, mit der es im Supersatz ohne Pause weitergeht.
    var supersetNextName: String? {
        let group = supersetGroup(of: currentExercise)
        guard group.count > 1, let pos = group.firstIndex(of: currentExercise) else { return nil }
        return group[(pos + 1)...].first { hasOpenSet($0) }.map { exercises[$0].name }
    }

    /// Nächste Übung nach der aktuellen (für die Vorschau).
    var nextExerciseName: String? {
        let i = currentExercise + 1
        return exercises.indices.contains(i) ? exercises[i].name : nil
    }

    func complete(exercise e: Int, set s: Int) {
        guard exercises.indices.contains(e), exercises[e].sets.indices.contains(s) else { return }
        exercises[e].sets[s].done = true
        lastActivity = Date()
        let set = exercises[e].sets[s]
        // Die nächsten noch offenen Sätze übernehmen Gewicht/Wdh, falls sie leer sind.
        for i in exercises[e].sets.indices where i > s && !exercises[e].sets[i].done && exercises[e].sets[i].type == set.type {
            if exercises[e].sets[i].weight == 0 { exercises[e].sets[i].weight = set.weight }
        }
        let warmup = set.type == .warmup
        let rest = warmup ? min(60, exercises[e].restSeconds) : exercises[e].restSeconds
        let ready = warmup ? nil : exercises[e].restMin

        // Supersatz: zuerst die nächste Übung der Gruppe ohne Pause, Pause erst nach der Runde.
        let group = supersetGroup(of: e)
        if group.count > 1, let pos = group.firstIndex(of: e) {
            let after = Array(group[(pos + 1)...])
            let before = Array(group[..<pos]) + [e]
            if let g = after.first(where: { hasOpenSet($0) }) {
                currentExercise = g
                currentSet = exercises[g].sets.firstIndex(where: { !$0.done }) ?? 0
                return   // direkt weiter, keine Pause
            }
            if let g = before.first(where: { hasOpenSet($0) }) {
                currentExercise = g
                currentSet = exercises[g].sets.firstIndex(where: { !$0.done }) ?? 0
                startRest(seconds: rest, ready: ready)   // Runde fertig → Pause
                return
            }
        }

        moveToNextOpen()
        if !isFinished { startRest(seconds: rest, ready: ready) }
    }

    private func hasOpenSet(_ e: Int) -> Bool { exercises[e].sets.contains { !$0.done } }

    func uncomplete(exercise e: Int, set s: Int) {
        guard exercises.indices.contains(e), exercises[e].sets.indices.contains(s) else { return }
        exercises[e].sets[s].done = false
        currentExercise = e
        currentSet = s
    }

    func startRest(seconds: Int, ready: Int? = nil) {
        let now = Date()
        restTotal = seconds
        restReady = ready.flatMap { $0 < seconds ? now.addingTimeInterval(TimeInterval($0)) : nil }
        restEnd = now.addingTimeInterval(TimeInterval(seconds))
    }

    /// Pause verlängern oder verkürzen (nie unter 1 Sekunde Rest).
    func addRest(_ seconds: Int) {
        guard let end = restEnd else { return }
        let new = max(Date().addingTimeInterval(1), end.addingTimeInterval(TimeInterval(seconds)))
        restTotal = max(1, restTotal + Int(new.timeIntervalSince(end).rounded()))
        if let ready = restReady, ready > new { restReady = nil }
        restEnd = new
    }

    func skipRest() { restEnd = nil; restReady = nil }

    func moveToNextOpen() {
        // Zuerst innerhalb der aktuellen Übung, dann in den folgenden, dann von vorne.
        let order = Array(currentExercise..<exercises.count) + Array(0..<currentExercise)
        for e in order {
            if let s = exercises[e].sets.firstIndex(where: { !$0.done }) {
                currentExercise = e
                currentSet = s
                return
            }
        }
    }

    func jump(toExercise e: Int) {
        guard exercises.indices.contains(e) else { return }
        currentExercise = e
        currentSet = exercises[e].sets.firstIndex(where: { !$0.done }) ?? max(0, exercises[e].sets.count - 1)
    }

    /// Übungen während des Trainings umsortieren (z. B. Gerät besetzt). Die aktuelle Übung bleibt ausgewählt.
    func moveExercises(fromOffsets: IndexSet, toOffset: Int) {
        let currentId = current?.id
        var list = exercises
        list.move(fromOffsets: fromOffsets, toOffset: toOffset)
        // Supersatz-Verbindungen nur behalten, wenn die Partner noch direkt nacheinander kommen.
        let oldNext: [UUID: UUID] = Dictionary(uniqueKeysWithValues: exercises.indices.compactMap { i in
            exercises[i].supersetWithNext == true && i + 1 < exercises.count ? (exercises[i].id, exercises[i + 1].id) : nil
        })
        for i in list.indices {
            let partner = oldNext[list[i].id]
            list[i].supersetWithNext = (partner != nil && i + 1 < list.count && list[i + 1].id == partner) ? true : nil
        }
        exercises = list
        if let id = currentId, let i = exercises.firstIndex(where: { $0.id == id }) { currentExercise = i }
    }

    func addSet(to e: Int, type: SetType = .normal) {
        guard exercises.indices.contains(e) else { return }
        let last = exercises[e].sets.last
        var weight = last?.weight ?? 0
        if type == .drop { weight = max(0, (weight * 0.75 / exercises[e].increment).rounded() * exercises[e].increment) }
        exercises[e].sets.append(DraftSet(type: type, weight: weight, reps: last?.reps ?? exercises[e].repMin))
        if e == currentExercise && currentDraftSet?.done == true { currentSet = exercises[e].sets.count - 1 }
    }

    func removeSet(exercise e: Int, set s: Int) {
        guard exercises.indices.contains(e), exercises[e].sets.indices.contains(s), exercises[e].sets.count > 1 else { return }
        exercises[e].sets.remove(at: s)
        guard currentExercise == e else { return }
        // Ein früherer Satz fällt weg: Der gewählte Satz bleibt gewählt.
        if s < currentSet { currentSet -= 1 }
        currentSet = min(currentSet, exercises[e].sets.count - 1)
    }

    /// Bewegtes Gewicht bis jetzt (ohne Aufwärmsätze).
    var volume: Double {
        exercises.flatMap(\.sets).filter { $0.done && $0.type != .warmup }.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    /// Ende des Trainings: jetzt. Liegt der letzte Satz über 30 Minuten zurück (Training vergessen zu beenden), zählt dieser.
    var endDate: Date { Date().timeIntervalSince(lastActivity) > 1800 ? lastActivity : Date() }

    func makeLog(end: Date, avgHR: Double?, maxHR: Double?, energy: Double?, source: String) -> WorkoutLog {
        let logged = exercises.compactMap { ex -> LoggedExercise? in
            let sets = ex.sets.filter(\.done).map { LoggedSet(type: $0.type, weight: $0.weight, reps: $0.reps, rir: $0.rir) }
            guard !sets.isEmpty else { return nil }
            return LoggedExercise(exerciseId: ex.exerciseId, sets: sets,
                                  plannedSets: ex.sets.filter { $0.type == .normal }.count)
        }
        return WorkoutLog(planId: planId, planName: planName, start: start, end: end, exercises: logged,
                          avgHeartRate: avgHR, maxHeartRate: maxHR, activeEnergy: energy, source: source,
                          readiness: readiness)
    }
}
