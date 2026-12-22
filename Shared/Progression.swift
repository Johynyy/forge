import Foundation

struct SetSuggestion: Hashable {
    var weight: Double
    var reps: Int
    var increased: Bool
}

enum Progression {
    /// Geschätztes Maximalgewicht für 1 Wiederholung (Epley-Formel).
    static func e1RM(weight: Double, reps: Int) -> Double {
        guard reps > 0, weight > 0 else { return 0 }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }

    /// Doppelte Progression:
    /// 1. Gleiches Gewicht, bis in ALLEN Arbeitssätzen die obere Wiederholungszahl geschafft ist.
    /// 2. Dann beim nächsten Mal mehr Gewicht und wieder unten im Bereich starten. Das gilt immer,
    ///    auch wenn sich das Training schwer angefühlt hat.
    /// Zusätzlich: War das letzte Training „zu leicht“, reicht es, wenn alle Sätze im Bereich waren.
    static func suggest(planExercise pe: PlanExercise, exercise: Exercise?, last: LoggedExercise?, feeling: String? = nil) -> SetSuggestion? {
        guard let last else { return nil }
        let work = last.sets.filter { $0.completed && $0.type == .normal }
        guard let top = work.map(\.weight).max(), let lowest = work.map(\.weight).min(),
              let worst = work.map(\.reps).min() else { return nil }
        let inc = pe.increment ?? exercise?.equipment.defaultIncrement ?? 2.5
        // Dieselbe Übung kann an einem anderen Tag weniger Sätze haben: es zählt, was damals geplant war.
        // Ältere Trainings haben den Wert nicht, dort genügen 3 Sätze.
        let allDone = work.count >= (last.plannedSets ?? min(pe.sets, 3))
        if allDone && (worst >= pe.repMax || (feeling == "leicht" && worst >= pe.repMin)) {
            // Bei verschiedenen Gewichten zählt das leichteste, damit der Sprung nie zu gross wird.
            return SetSuggestion(weight: max(top, lowest + inc), reps: pe.repMin, increased: true)
        }
        let minAtTop = work.filter { $0.weight == top }.map(\.reps).min() ?? pe.repMin
        return SetSuggestion(weight: top, reps: min(pe.repMax, max(pe.repMin, minAtTop + 1)), increased: false)
    }

    /// Aufwärmsätze aus dem Arbeitsgewicht ableiten (gerundet auf den Gewichtssprung).
    static func warmups(count: Int, workWeight: Double, increment: Double) -> [(weight: Double, reps: Int)] {
        guard count > 0, workWeight > 0 else { return [] }
        let steps: [(Double, Int)]
        switch count {
        case 1: steps = [(0.6, 6)]
        case 2: steps = [(0.5, 8), (0.75, 4)]
        default: steps = [(0.4, 10), (0.6, 6), (0.8, 3)] + Array(repeating: (0.9, 1), count: count - 3)
        }
        let inc = max(increment, 0.5)
        return steps.map { (max(0, (workWeight * $0.0 / inc).rounded() * inc), $0.1) }
    }

    /// Sinnvolle Reihenfolge: Grundübungen vor Isolation, grosse vor kleinen Muskeln, Bauch am Schluss.
    static func sortSensibly(_ items: [PlanExercise], custom: [Exercise]) -> [PlanExercise] {
        func key(_ pe: PlanExercise) -> (Int, Int, Int) {
            guard let ex = ExerciseLibrary.exercise(pe.exerciseId, custom: custom) else { return (9, 9, 9) }
            let prio = ex.primary.map(\.priority).min() ?? 5
            let isCore = ex.primary.allSatisfy { $0.region == .bauch } ? 1 : 0
            return (isCore, ex.mechanic == .compound ? 0 : 1, prio)
        }
        return items.enumerated().sorted { a, b in
            let ka = key(a.element), kb = key(b.element)
            if ka != kb { return ka < kb }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// Leichte Tage und lockere Wochen zählen nicht für die Steigerung.
    static func isReduced(_ log: WorkoutLog) -> Bool { log.readiness == "leicht" || log.readiness == "deload" }

    /// Letztes Training je Übung aus dem Verlauf.
    /// Trainings an leichten Tagen / in der lockeren Woche werden übersprungen, sonst würde das reduzierte
    /// Gewicht als neues Ausgangsgewicht gelten. Gibt es nur solche, werden sie trotzdem genommen.
    static func lastByExercise(_ logs: [WorkoutLog]) -> [String: LoggedExercise] {
        var result: [String: LoggedExercise] = [:]
        var fallback: [String: LoggedExercise] = [:]
        for log in logs.sorted(by: { $0.start > $1.start }) {
            for ex in log.exercises where !ex.workSets.isEmpty {
                if isReduced(log) {
                    if fallback[ex.exerciseId] == nil { fallback[ex.exerciseId] = ex }
                } else if result[ex.exerciseId] == nil {
                    result[ex.exerciseId] = ex
                }
            }
        }
        return fallback.merging(result) { _, normal in normal }
    }

    /// Stillstand: In den letzten 3 normalen Trainings mit dieser Übung wurde weder das Gewicht
    /// noch die Wiederholungen beim schwersten Gewicht gegenüber dem bisherigen Bestwert gesteigert.
    static func plateaus(_ logs: [WorkoutLog]) -> Set<String> {
        var sessions: [String: [(weight: Double, reps: Int)]] = [:]
        for log in logs.sorted(by: { $0.start < $1.start }) where !isReduced(log) {
            for ex in log.exercises {
                let work = ex.workSets.filter { $0.type == .normal }
                guard let top = work.map(\.weight).max(), top > 0 else { continue }
                let reps = work.filter { $0.weight == top }.reduce(0) { $0 + $1.reps }
                sessions[ex.exerciseId, default: []].append((top, reps))
            }
        }
        func better(_ a: (weight: Double, reps: Int), than b: (weight: Double, reps: Int)) -> Bool {
            a.weight > b.weight || (a.weight == b.weight && a.reps > b.reps)
        }
        var result = Set<String>()
        for (id, s) in sessions where s.count >= 4 {
            let earlier = s.dropLast(3)
            guard var best = earlier.first else { continue }
            for e in earlier where better(e, than: best) { best = e }
            if !s.suffix(3).contains(where: { better($0, than: best) }) { result.insert(id) }
        }
        return result
    }

    /// Gefühl des letzten Trainings je Übung.
    static func lastFeelingByExercise(_ logs: [WorkoutLog]) -> [String: String] {
        var result: [String: String] = [:]
        for log in logs.sorted(by: { $0.start > $1.start }) where !isReduced(log) {
            for ex in log.exercises where result[ex.exerciseId] == nil {
                if let f = log.feeling { result[ex.exerciseId] = f } else { result[ex.exerciseId] = "" }
            }
        }
        return result.filter { !$0.value.isEmpty }
    }

    /// Sätze pro Muskel (Hauptmuskel = 1, Nebenmuskel = 0.5).
    static func setsPerMuscle(_ logs: [WorkoutLog], custom: [Exercise]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for log in logs {
            for le in log.exercises {
                guard let ex = ExerciseLibrary.exercise(le.exerciseId, custom: custom) else { continue }
                let n = Double(le.workSets.count)
                guard n > 0 else { continue }
                for m in ex.primary { result[m, default: 0] += n }
                for m in ex.secondary { result[m, default: 0] += n * 0.5 }
            }
        }
        return result
    }
}
