import SwiftUI

/// Zahlen für eine Woche (Montag bis Sonntag).
struct WeeklyReport {
    struct Gain: Identifiable { let id: String; let name: String; let before: Double; let now: Double }

    let start: Date
    let end: Date
    let workouts: Int
    let goal: Int
    let sets: Int
    let volume: Double
    let previousVolume: Double
    let gains: [Gain]
    let weightChange: Double?
    let avgKcal: Double?
    let avgProtein: Double?
    let kcalGoal: Double
    let proteinGoal: Double
    let setsPerMuscle: [Muscle: Double]

    /// Bericht für die Woche, die `date` enthält.
    static func make(store: AppStore, healthAverage: Double?, weekOf date: Date) -> WeeklyReport {
        let cal = AppStore.weekCalendar
        let start = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
        let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
        let before = cal.date(byAdding: .day, value: -7, to: start) ?? start
        let logs = store.logs.filter { $0.start >= start && $0.start < end }

        // Stärker geworden: bestes geschätztes Maximum dieser Woche gegen das beste davor.
        let gains: [Gain] = Set(logs.flatMap { $0.exercises.map(\.exerciseId) }).compactMap { id in
            let h = store.history(for: id)
            let old = h.filter { $0.date < start }.map(\.e1rm).max() ?? 0
            let new = h.filter { $0.date >= start && $0.date < end }.map(\.e1rm).max() ?? 0
            return old > 0 && new > old ? Gain(id: id, name: store.exerciseName(id), before: old, now: new) : nil
        }
        .sorted { $0.now / $0.before > $1.now / $1.before }

        // Gewicht: letzter Eintrag dieser Woche gegen den letzten davor.
        let weights = store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        var weightChange: Double?
        if let now = weights.last(where: { $0.date < end && $0.date >= start })?.weight,
           let old = weights.last(where: { $0.date < start })?.weight { weightChange = now - old }

        // Ernährung: Schnitt der Tage mit Einträgen.
        var days: [String: Macros] = [:]
        for f in store.foods where f.date >= start && f.date < end {
            let key = store.dayKey(f.date)
            days[key] = (days[key] ?? .zero) + f.macros
        }
        let n = Double(days.count)
        let goals = store.nutritionGoals(healthAverage: healthAverage)
        return WeeklyReport(
            start: start, end: end, workouts: logs.count, goal: store.weeklyGoal,
            sets: logs.reduce(0) { $0 + $1.workSetCount },
            volume: logs.reduce(0) { $0 + $1.volume },
            previousVolume: store.logs.filter { $0.start >= before && $0.start < start }.reduce(0) { $0 + $1.volume },
            gains: Array(gains.prefix(6)), weightChange: weightChange,
            avgKcal: n > 0 ? days.values.reduce(0) { $0 + $1.kcal } / n : nil,
            avgProtein: n > 0 ? days.values.reduce(0) { $0 + $1.protein } / n : nil,
            kcalGoal: goals.kcal, proteinGoal: goals.protein,
            setsPerMuscle: Progression.setsPerMuscle(logs, custom: store.customExercises))
    }

    /// Kurzes, ehrliches Fazit.
    var headline: String {
        let stronger = "\(gains.count) Übung\(gains.count == 1 ? "" : "en") stärker"
        if workouts == 0 { return "Kein Training in dieser Woche." }
        if workouts >= goal { return gains.isEmpty ? "Alle Trainings geschafft." : "Alle Trainings geschafft und in \(stronger)." }
        return "\(workouts) von \(goal) Trainings" + (gains.isEmpty ? "." : ", in \(stronger).")
    }
}

struct WeeklyReportView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    @Environment(\.dismiss) private var dismiss
    /// 0 = aktuelle Woche, −1 = letzte Woche. Am Montag ist die letzte Woche gemeint, weil die neue erst beginnt.
    @State private var week = Calendar.current.component(.weekday, from: Date()) == 2 ? -1 : 0

    var body: some View {
        let date = AppStore.weekCalendar.date(byAdding: .weekOfYear, value: week, to: Date()) ?? Date()
        let r = WeeklyReport.make(store: store, healthAverage: health.dailyAverage7, weekOf: date)
        NavigationStack {
            Page(title: "Deine Woche",
                 subtitle: "\(Fmt.shortDateFormatter.string(from: r.start)) bis \(Fmt.shortDateFormatter.string(from: r.end.addingTimeInterval(-1)))") {
                ChoiceRow(options: [(-1, "Letzte Woche"), (0, "Diese Woche")], selection: week, height: 44) { week = $0 }
                Card(spacing: 16) {
                    Text(r.headline).font(.app(18, .semibold)).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Stat(value: "\(r.workouts)/\(r.goal)", label: "Trainings", size: 30)
                        Stat(value: "\(r.sets)", label: "Sätze", size: 30)
                        Stat(value: Fmt.number(r.volume), unit: "kg", label: "bewegt", size: 30)
                    }
                    // Eine laufende Woche mit einer ganzen zu vergleichen, wäre immer ein Minus.
                    if week < 0 && r.previousVolume > 0 && r.volume > 0 {
                        HStack {
                            Text("Bewegtes Gewicht zur Vorwoche").font(.app(15)).foregroundStyle(Theme.secondary)
                            Spacer()
                            ChangeBadge(percent: (r.volume / r.previousVolume - 1) * 100)
                        }
                    }
                }
                Card {
                    CardTitle(text: "Hier bist du stärker geworden")
                    if r.gains.isEmpty {
                        Text("Noch nichts in dieser Woche. Mehr Gewicht oder mehr Wiederholungen als je zuvor erscheinen hier.")
                            .font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                    ForEach(r.gains) { g in
                        HStack(spacing: 12) {
                            ExerciseThumb(exerciseId: g.id, size: 40)
                            Text(g.name).font(.app(15, .medium)).lineLimit(2).multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Text("\(Fmt.signed(g.now - g.before)) kg").font(.app(15, .semibold)).monospacedDigit().foregroundStyle(Theme.accentText)
                        }
                    }
                }
                Card {
                    CardTitle(text: "Trainierte Muskeln")
                    MuscleMapView(values: r.setsPerMuscle, maxValue: 16).frame(height: 300)
                }
                Card {
                    CardTitle(text: "Körper und Ernährung")
                    ValueRow(label: "Gewicht zur Vorwoche", value: r.weightChange.map { "\(Fmt.signed($0)) kg" } ?? "zu wenig Einträge")
                    ValueRow(label: "Kalorien pro Tag", value: r.avgKcal.map { "\(Fmt.number($0)) von \(Fmt.number(r.kcalGoal))" } ?? "keine Einträge")
                    ValueRow(label: "Eiweiss pro Tag", value: r.avgProtein.map { "\(Int($0)) von \(Int(r.proteinGoal)) g" } ?? "keine Einträge")
                    if r.avgKcal != nil {
                        Text("Gezählt werden nur Tage, an denen du etwas eingetragen hast.").font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}
