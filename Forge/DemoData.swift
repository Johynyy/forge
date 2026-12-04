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

    static var foods: [FoodEntry] {
        let cal = Calendar.current
        func at(_ h: Int) -> Date { cal.date(bySettingHour: h, minute: 15, second: 0, of: Date()) ?? Date() }
        return [
            FoodEntry(date: at(7), meal: .fruehstueck, title: "Haferflocken mit Banane & Milch", items: [
                FoodItem(name: "Haferflocken", grams: 80, macros: Macros(kcal: 300, protein: 11, carbs: 48, fat: 6)),
                FoodItem(name: "Vollmilch", grams: 300, macros: Macros(kcal: 195, protein: 10, carbs: 14, fat: 11)),
                FoodItem(name: "Banane", grams: 120, macros: Macros(kcal: 105, protein: 1, carbs: 27, fat: 0))
            ], confidence: "hoch"),
            FoodEntry(date: at(12), meal: .mittag, title: "Poulet mit Reis & Gemüse", items: [
                FoodItem(name: "Pouletbrust", grams: 180, macros: Macros(kcal: 300, protein: 56, carbs: 0, fat: 7)),
                FoodItem(name: "Reis gekocht", grams: 250, macros: Macros(kcal: 325, protein: 6, carbs: 70, fat: 1)),
                FoodItem(name: "Olivenöl", grams: 10, macros: Macros(kcal: 90, protein: 0, carbs: 0, fat: 10))
            ], confidence: "mittel"),
            FoodEntry(date: at(15), meal: .snack, title: "Proteinshake", items: [
                FoodItem(name: "Whey mit Milch", grams: 330, macros: Macros(kcal: 290, protein: 35, carbs: 18, fat: 8))
            ], confidence: "hoch")
        ]
    }

    static var body: [BodyEntry] {
        (0..<8).map { w in
            BodyEntry(date: Date().addingTimeInterval(-Double(7 - w) * 7 * 86400), weight: 68 + Double(w) * 0.35, arm: 32 + Double(w) * 0.1, waist: 76)
        }
    }
}
