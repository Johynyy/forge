import Foundation

/// Beispieldaten NUR für den Simulator (automatische Screenshots und Tests auf GitHub).
/// Aktiv mit dem Startargument `-demoData YES`. Auf echten Geräten nie, und es wird nie etwas gespeichert.
enum DemoData {
    static var isEnabled: Bool {
        #if targetEnvironment(simulator)
        return UserDefaults.standard.bool(forKey: "demoData")
        #else
        return false
        #endif
    }

    /// Startargument gesetzt? Damit öffnen die Screenshots einen bestimmten Bildschirm.
    static func wants(_ key: String) -> Bool { isEnabled && UserDefaults.standard.bool(forKey: key) }

    /// Seite für einen Screenshot so weit nach unten scrollen (`-demoScroll 700`).
    static var scrolled: CGFloat { isEnabled ? CGFloat(UserDefaults.standard.integer(forKey: "demoScroll")) : 0 }

    static func make() -> AppData {
        var d = AppData()
        d.adoptCurrentPlan()
        guard !wants("demoEmpty") else { return d }
        d.logs = logs(for: d.plans)
        d.foods = foods
        d.water = [AppStore.dayKeyFormatter.string(from: Date()): 1250]
        d.body = body
        d.settings.heightCm = 178
        if d.plans.indices.contains(0), d.plans[0].exercises.indices.contains(0) { d.plans[0].exercises[0].note = "Sitz 4, Polster 2" }
        return d
    }

    /// Angefangenes Training, um die Karte „Weitermachen“ zu zeigen.
    static func unfinishedWorkout(plans: [WorkoutPlan]) -> WorkoutSessionModel.Snapshot? {
        guard wants("demoUnfinished"), let plan = plans.first else { return nil }
        let m = WorkoutSessionModel(plan: plan, custom: [], last: Progression.lastByExercise(logs(for: plans)))
        for _ in 0..<5 { m.complete(exercise: m.currentExercise, set: m.currentSet) }
        return m.snapshot
    }

    /// Bringt ein gerade geöffnetes Training in den gewünschten Zustand.
    static func prepare(_ m: WorkoutSessionModel) {
        guard isEnabled else { return }
        let n = UserDefaults.standard.integer(forKey: "demoSets")
        for _ in 0..<n where !m.isFinished { m.complete(exercise: m.currentExercise, set: m.currentSet) }
        if !wants("demoRest") { m.skipRest() }
    }

    static func open(_ nav: Navigator, _ store: AppStore) {
        guard nav.session == nil, let plan = store.nextPlan else { return }
        if wants("demoWorkout") {
            if wants("demoSuperset") {
                var p = store.plans[0]
                if let i = p.exercises.firstIndex(where: { $0.exerciseId.hasPrefix("trizeps") }) {
                    p.exercises[i].supersetWithNext = true
                    p.exercises = Array(p.exercises[i...])
                }
                nav.start(p, store: store, checkIn: false)
            } else {
                nav.start(plan, store: store, checkIn: false)
            }
        } else if wants("demoCheckIn") {
            nav.start(plan, store: store)
        }
    }

    // MARK: Daten

    /// Startgewichte, damit die Beispiele realistisch aussehen.
    private static let startWeights: [String: Double] = [
        "latziehen-breit": 45, "beinpresse": 100, "brustpresse-maschine": 40, "seitheben-stehend-maschine": 15,
        "trizepsdruecken-am-kabel-seil": 20, "kabelcurls-stange": 20, "wadenheben-an-der-beinpresse": 80,
        "rudermaschine-brust-gestuetzt": 45, "schraege-brustpresse-maschine": 30, "beinbeuger-sitzend": 35,
        "seitheben-am-kabel-einarmig": 5, "reverse-butterfly-maschine": 25, "hammercurls-am-kabel-seil": 17.5,
        "rueckenstrecker-hyperextension": 0, "latziehen-eng-neutral": 45, "dip-maschine-sitzend": 40,
        "beinstrecker-maschine": 40, "butterfly-maschine": 30, "crunch-maschine": 30
    ]

    /// Acht Wochen Training, mit derselben Steigerungsregel wie in der App.
    static func logs(for plans: [WorkoutPlan]) -> [WorkoutLog] {
        guard !plans.isEmpty else { return [] }
        let cal = Calendar.current
        var result: [WorkoutLog] = []
        var last: [String: LoggedExercise] = [:]
        let days = (1...58).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: Date()) }
            .filter { SamplePlans.trainingDays.contains(cal.component(.weekday, from: $0)) }
        for (n, day) in days.enumerated() {
            let plan = plans[n % plans.count]
            guard let start = cal.date(bySettingHour: 17, minute: 20, second: 0, of: day) else { continue }
            let exercises: [LoggedExercise] = plan.exercises.enumerated().map { i, pe in
                let s = Progression.suggest(planExercise: pe, exercise: ExerciseLibrary.exercise(pe.exerciseId, custom: []), last: last[pe.exerciseId])
                let weight = s?.weight ?? startWeights[pe.exerciseId] ?? 20
                let target = s?.reps ?? pe.repMin
                let strong = (n + i) % 3 != 0
                let sets = (0..<pe.sets).map { k in
                    LoggedSet(weight: weight, reps: min(pe.repMax, max(pe.repMin, target + (strong ? 2 : 0) - (strong ? 0 : k))))
                }
                let logged = LoggedExercise(exerciseId: pe.exerciseId, sets: sets, plannedSets: pe.sets)
                last[pe.exerciseId] = logged
                return logged
            }
            result.append(WorkoutLog(planId: plan.id, planName: plan.name, start: start, end: start.addingTimeInterval(3300 + Double(n % 4) * 240),
                                     exercises: exercises, avgHeartRate: 118, maxHeartRate: 162, activeEnergy: 380, source: "phone"))
        }
        return result
    }

    private static var foods: [FoodEntry] {
        func at(_ h: Int) -> Date { Calendar.current.date(bySettingHour: h, minute: 15, second: 0, of: Date()) ?? Date() }
        return [
            FoodEntry(date: at(7), meal: .fruehstueck, title: "Haferflocken mit Banane und Milch", items: [
                FoodItem(name: "Haferflocken", grams: 80, macros: Macros(kcal: 300, protein: 11, carbs: 48, fat: 6)),
                FoodItem(name: "Vollmilch", grams: 300, macros: Macros(kcal: 195, protein: 10, carbs: 14, fat: 11)),
                FoodItem(name: "Banane", grams: 120, macros: Macros(kcal: 105, protein: 1, carbs: 27, fat: 0))
            ], confidence: "hoch"),
            FoodEntry(date: at(12), meal: .mittag, title: "Poulet mit Reis und Gemüse", items: [
                FoodItem(name: "Pouletbrust", grams: 180, macros: Macros(kcal: 300, protein: 56, carbs: 0, fat: 7)),
                FoodItem(name: "Reis gekocht", grams: 250, macros: Macros(kcal: 325, protein: 6, carbs: 70, fat: 1)),
                FoodItem(name: "Olivenöl", grams: 10, macros: Macros(kcal: 90, protein: 0, carbs: 0, fat: 10))
            ], confidence: "mittel"),
            FoodEntry(date: at(15), meal: .snack, title: "Proteinshake", items: [
                FoodItem(name: "Whey mit Milch", grams: 330, macros: Macros(kcal: 290, protein: 35, carbs: 18, fat: 8))
            ], confidence: "hoch")
        ]
    }

    private static var body: [BodyEntry] {
        (0..<8).map { w in
            BodyEntry(date: Date().addingTimeInterval(-Double(7 - w) * 7 * 86400), weight: 68 + Double(w) * 0.35,
                      arm: 32 + Double(w) * 0.1, waist: 76)
        }
    }
}
