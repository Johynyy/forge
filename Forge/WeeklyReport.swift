import SwiftUI

/// Zahlen für eine Woche (Montag–Sonntag).
struct WeeklyReport {
    struct Gain: Identifiable { let id: String; let name: String; let before: Double; let now: Double }

    let start: Date
    let end: Date
    let workouts: Int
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
    let lowPriorityMuscles: [Muscle]

    /// Bericht für die Woche, die `date` enthält (Standard: aktuelle Woche).
    static func make(store: AppStore, healthAverage: Double?, weekOf date: Date = Date()) -> WeeklyReport {
        let cal = AppStore.weekCalendar
        let start = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
        let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
        let prevStart = cal.date(byAdding: .day, value: -7, to: start) ?? start

        let logs = store.logs.filter { $0.start >= start && $0.start < end }
        let prevLogs = store.logs.filter { $0.start >= prevStart && $0.start < start }

        // Stärker geworden: bestes e1RM diese Woche vs. bestes davor.
        var gains: [Gain] = []
        let ids = Set(logs.flatMap { $0.exercises.map(\.exerciseId) })
        for id in ids {
            let h = store.history(for: id)
            let before = h.filter { $0.date < start }.map(\.e1rm).max() ?? 0
            let now = h.filter { $0.date >= start && $0.date < end }.map(\.e1rm).max() ?? 0
            if before > 0 && now > before, let ex = store.exercise(id) {
                gains.append(Gain(id: id, name: ex.name, before: before, now: now))
            }
        }
        gains.sort { ($0.now - $0.before) / $0.before > ($1.now - $1.before) / $1.before }

        // Gewicht: letzter Eintrag dieser Woche vs. letzter davor.
        let weights = store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        let wNow = weights.last { $0.date < end && $0.date >= start }?.weight
        let wBefore = weights.last { $0.date < start }?.weight
        let weightChange = (wNow != nil && wBefore != nil) ? wNow! - wBefore! : nil

        // Ernährung: Durchschnitt der Tage mit Einträgen.
        var dayTotals: [String: Macros] = [:]
        for f in store.foods where f.date >= start && f.date < end {
            dayTotals[store.dayKey(f.date), default: .zero] = dayTotals[store.dayKey(f.date), default: .zero] + f.macros
        }
        let n = Double(dayTotals.count)
        let goals = store.nutritionGoals(healthAverage: healthAverage)

        let perMuscle = Progression.setsPerMuscle(logs, custom: store.customExercises)
        let priority: [Muscle] = [.latissimus, .schulterSeite, .brust, .bizeps, .trizeps, .obererRuecken]

        return WeeklyReport(
            start: start, end: end,
            workouts: logs.count,
            sets: logs.reduce(0) { $0 + $1.workSetCount },
            volume: logs.reduce(0) { $0 + $1.volume },
            previousVolume: prevLogs.reduce(0) { $0 + $1.volume },
            gains: Array(gains.prefix(5)),
            weightChange: weightChange,
            avgKcal: n > 0 ? dayTotals.values.reduce(0) { $0 + $1.kcal } / n : nil,
            avgProtein: n > 0 ? dayTotals.values.reduce(0) { $0 + $1.protein } / n : nil,
            kcalGoal: goals.kcal, proteinGoal: goals.protein,
            setsPerMuscle: perMuscle,
            lowPriorityMuscles: priority.filter { (perMuscle[$0] ?? 0) < 10 }
        )
    }

    /// Ein kurzes, ehrliches Fazit in einem Satz.
    var headline: String {
        if workouts == 0 { return "Diese Woche noch kein Training. Nächste Woche zählt!" }
        if workouts >= 3 && !gains.isEmpty { return "Starke Woche: \(workouts) Trainings und \(gains.count) Übung\(gains.count == 1 ? "" : "en") stärker." }
        if workouts >= 3 { return "Alle Trainings geschafft. Jetzt die Gewichte steigern." }
        return "\(workouts) von 3 Trainings. Da geht noch mehr."
    }
}

struct WeeklyReportView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @Environment(\.dismiss) private var dismiss

    private static let range: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "de_CH"); f.dateFormat = "d. MMM"; return f
    }()

    var body: some View {
        let r = WeeklyReport.make(store: store, healthAverage: health.dailyAverage7)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(Self.range.string(from: r.start)) – \(Self.range.string(from: r.end.addingTimeInterval(-1)))".uppercased())
                            .font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                        HeadlineText(text: "Deine Woche", size: 34)
                        Text(r.headline).font(.app(16, .bold))
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(GlowBackground(color: Theme.accent))

                    HStack(spacing: 10) {
                        tile("\(r.workouts)/3", "Trainings")
                        tile("\(r.sets)", "Sätze")
                        tile(Fmt.number(r.volume), "kg bewegt")
                    }
                    if r.previousVolume > 0 {
                        let pct = (r.volume / r.previousVolume - 1) * 100
                        HStack { Text("Bewegtes Gewicht vs. Vorwoche").font(.app(14)); Spacer(); ChangeBadge(percent: pct) }
                            .padding(14).cardStyle(radius: 16)
                    }

                    Card {
                        SectionTitle(text: "Hier bist du stärker geworden")
                        if r.gains.isEmpty {
                            Text("Diese Woche kein neuer Rekord. Tipp: Schaffst du das obere Ende der Wiederholungen, nimm beim nächsten Mal mehr Gewicht.")
                                .font(.app(13)).foregroundStyle(.secondary)
                        }
                        ForEach(r.gains) { g in
                            HStack {
                                Text(g.name).font(.app(15, .bold)).lineLimit(1)
                                Spacer()
                                Text("+\(Fmt.weight(((g.now - g.before) * 10).rounded() / 10)) kg").font(.app(15, .heavy, italic: true))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }

                    Card {
                        SectionTitle(text: "Trainierte Muskeln")
                        MuscleMapView(values: r.setsPerMuscle, maxValue: 16).frame(height: 300)
                        if !r.lowPriorityMuscles.isEmpty {
                            Text("Unter 10 Sätzen (wichtig für deine Breite): \(r.lowPriorityMuscles.map(\.name).joined(separator: ", ")).")
                                .font(.app(13)).foregroundStyle(.secondary)
                        }
                    }

                    Card {
                        SectionTitle(text: "Körper & Ernährung")
                        row("Gewicht diese Woche", r.weightChange.map { "\($0 >= 0 ? "+" : "")\(Fmt.weight(($0 * 10).rounded() / 10)) kg" } ?? "keine 2 Messungen")
                        row("Ø Kalorien (Tage mit Einträgen)", r.avgKcal.map { "\(Fmt.number($0)) / \(Fmt.number(r.kcalGoal))" } ?? "keine Einträge")
                        row("Ø Eiweiss", r.avgProtein.map { "\(Int($0)) / \(Int(r.proteinGoal)) g" } ?? "–")
                        if let w = r.weightChange, w < 0.1 {
                            Text("Als Hardgainer: Nimmst du nicht zu, iss täglich etwa 150–300 kcal mehr.")
                                .font(.app(13)).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Wochenbericht")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }

    private func tile(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(v).font(.app(22, .heavy, italic: true)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(l).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).cardStyle(radius: 18)
    }

    private func row(_ l: String, _ v: String) -> some View {
        HStack { Text(l).font(.app(14)); Spacer(); Text(v).font(.app(14, .bold)).monospacedDigit() }
    }
}
