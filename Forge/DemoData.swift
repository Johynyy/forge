import Foundation

/// Beispieldaten NUR für den Simulator (automatische Screenshots auf GitHub).
/// Wird mit dem Startargument `-demoData YES` aktiviert. Auf echten Geräten nie aktiv.
enum DemoData {
    static var isEnabled: Bool {
        #if targetEnvironment(simulator)
        return UserDefaults.standard.bool(forKey: "demoData")
        #else
        return false
        #endif
    }

    static func logs(for plans: [WorkoutPlan], custom: [Exercise]) -> [WorkoutLog] {
        guard !plans.isEmpty else { return [] }
        let cal = Calendar.current
        var result: [WorkoutLog] = []
        let sessions = 22
        for n in 0..<sessions {
            let plan = plans[n % plans.count]
            let daysAgo = (sessions - n) * 7 / 3
            guard let start = cal.date(byAdding: .day, value: -daysAgo, to: Date())?.addingTimeInterval(-3600 * 2) else { continue }
            let progress = Double(n) / Double(sessions)
            let exercises: [LoggedExercise] = plan.exercises.map { pe in
                let ex = ExerciseLibrary.exercise(pe.exerciseId, custom: custom)
                let base: Double = ex?.mechanic == .compound ? 50 : 12
                let inc = pe.increment ?? ex?.equipment.defaultIncrement ?? 2.5
                let weight = ((base * (1 + 0.25 * progress)) / inc).rounded() * inc
                let sets = (0..<pe.sets).map { s in
                    LoggedSet(weight: weight, reps: max(pe.repMin, pe.repMax - s - (n % 3)))
                }
                return LoggedExercise(exerciseId: pe.exerciseId, sets: sets)
            }
            result.append(WorkoutLog(planId: plan.id, planName: plan.name, start: start, end: start.addingTimeInterval(3900),
                                     exercises: exercises, avgHeartRate: 118, maxHeartRate: 162, activeEnergy: 380, source: "watch"))
        }
        return result
    }

    static var body: [BodyEntry] {
        (0..<8).map { w in
            BodyEntry(date: Date().addingTimeInterval(-Double(7 - w) * 7 * 86400), weight: 68 + Double(w) * 0.35, arm: 32 + Double(w) * 0.1, waist: 76)
        }
    }
}
