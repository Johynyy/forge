import Charts
import SwiftUI

/// Zeitraum für die Übersicht (rollend, damit der Vergleich mit dem Zeitraum davor fair ist).
enum StatsPeriod: Int, CaseIterable, Identifiable {
    case week, month, quarter, year
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .week: return "7 Tage"
        case .month: return "30 Tage"
        case .quarter: return "3 Monate"
        case .year: return "Jahr"
        }
    }

    var days: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .quarter: return 91
        case .year: return 365
        }
    }

    var compareText: String {
        switch self {
        case .week: return "Verglichen mit den 7 Tagen davor."
        case .month: return "Verglichen mit den 30 Tagen davor."
        case .quarter: return "Verglichen mit den 3 Monaten davor."
        case .year: return "Verglichen mit dem Jahr davor."
        }
    }

    var start: Date { Date().addingTimeInterval(-Double(days) * 86400) }
}

enum StatsDest: Hashable { case muscles, records, workouts }

struct StatsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var path = NavigationPath()
    @State private var period: StatsPeriod = .month

    var body: some View {
        NavigationStack(path: $path) {
            Page(title: "Fortschritt") {
                if store.logs.isEmpty { EmptyProgress() } else { dashboard }
            }
            .tabRoot()
            .navigationDestination(for: StatsDest.self) { dest in
                switch dest {
                case .muscles: MuscleStatsView()
                case .records: RecordsView()
                case .workouts: AllWorkoutsView()
                }
            }
            .navigationDestination(for: Exercise.self) { ExerciseStatsView(exercise: $0) }
            .navigationDestination(for: WorkoutLog.self) { WorkoutDetailView(log: $0) }
            .onAppear {
                guard DemoData.isEnabled, path.isEmpty else { return }
                switch UserDefaults.standard.string(forKey: "demoStats") {
                case "muscles": path.append(StatsDest.muscles)
                case "records": path.append(StatsDest.records)
                case "workouts": path.append(StatsDest.workouts)
                case "exercise": if let ex = store.exercise("brustpresse-maschine") { path.append(ex) }
                case "workout": if let log = store.sortedLogs.first { path.append(log) }
                default: break
                }
            }
        }
    }

    @ViewBuilder private var dashboard: some View {
        ChoiceRow(options: StatsPeriod.allCases.map { (value: $0, label: $0.label) }, selection: period, height: 44) { period = $0 }
        KeyFiguresCard(period: period)
        MainExercisesCard(since: period.start)
        NewRecordsCard(since: period.start)
        TrendCard(period: period)
        CalendarCard()
        NavigationLink(value: StatsDest.muscles) { MusclesCard(period: period) }.buttonStyle(RowButtonStyle())
        WeightTrendCard(since: period.start)
        RecentWorkoutsCard()
    }
}

/// Solange noch kein Training gespeichert ist.
private struct EmptyProgress: View {
    @EnvironmentObject private var store: AppStore

    /// Die drei Körperbereiche mit den meisten geplanten Sätzen.
    private var focus: String {
        var byRegion: [MuscleRegion: Double] = [:]
        for (m, v) in store.plannedSetsPerMuscle { byRegion[m.region, default: 0] += v }
        return byRegion.sorted { $0.value > $1.value }.prefix(3).map(\.key.name).joined(separator: ", ")
    }

    var body: some View {
        Notice(icon: "chart.line.uptrend.xyaxis", title: "Noch keine Trainings",
               text: "Nach dem ersten Training siehst du hier Kurven, Bestwerte und wo du stärker wirst.")
        NavigationLink(value: StatsDest.muscles) {
            Card {
                CardTitle(text: "So trainiert dein Plan pro Woche", chevron: true)
                MuscleMapView(values: store.plannedSetsPerMuscle, maxValue: 16).frame(height: 300)
                Text("Je dunkler das Rot, desto mehr Sätze. Schwerpunkt: \(focus).").font(.app(14)).foregroundStyle(Theme.secondary)
            }
        }
        .buttonStyle(RowButtonStyle())
    }
}

// MARK: - Karten der Übersicht

private struct KeyFiguresCard: View {
    @EnvironmentObject private var store: AppStore
    let period: StatsPeriod

    private struct Totals {
        var count = 0.0, sets = 0.0, tons = 0.0, hours = 0.0
        init(_ logs: [WorkoutLog]) {
            for l in logs {
                count += 1
                sets += Double(l.workSetCount)
                tons += l.volume / 1000
                hours += l.duration / 3600
            }
        }
    }

    var body: some View {
        let start = period.start
        let before = start.addingTimeInterval(-Double(period.days) * 86400)
        let now = Totals(store.logs.filter { $0.start >= start })
        let previous = Totals(store.logs.filter { $0.start >= before && $0.start < start })
        Card(spacing: 16) {
            Grid(horizontalSpacing: 16, verticalSpacing: 18) {
                GridRow {
                    figure("\(Int(now.count))", nil, "Trainings", now.count, previous.count)
                    figure(String(format: "%.1f", now.hours), "h", "Trainingszeit", now.hours, previous.hours)
                }
                GridRow {
                    figure(Fmt.number(now.sets), nil, "Sätze", now.sets, previous.sets)
                    figure(String(format: "%.1f", now.tons), "t", "bewegt", now.tons, previous.tons)
                }
            }
            Text(period.compareText).font(.app(13)).foregroundStyle(Theme.secondary)
        }
    }

    private func figure(_ value: String, _ unit: String?, _ label: String, _ now: Double, _ before: Double) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Stat(value: value, unit: unit, label: label, size: 34)
            if before > 0 { ChangeBadge(percent: (now / before - 1) * 100).padding(.top, 10) }
        }
    }
}

/// Balken pro Woche (beim Jahr pro Monat), die aktuelle ist hervorgehoben.
private struct TrendCard: View {
    @EnvironmentObject private var store: AppStore
    let period: StatsPeriod
    @State private var metric: Metric = .workouts

    enum Metric: String, CaseIterable, Identifiable {
        case workouts = "Trainings", sets = "Sätze", tons = "Tonnen", hours = "Stunden"
        var id: String { rawValue }
        func value(_ logs: [WorkoutLog]) -> Double {
            switch self {
            case .workouts: return Double(logs.count)
            case .sets: return Double(logs.reduce(0) { $0 + $1.workSetCount })
            case .tons: return logs.reduce(0) { $0 + $1.volume } / 1000
            case .hours: return logs.reduce(0) { $0 + $1.duration } / 3600
            }
        }
    }

    private struct Bucket: Identifiable {
        let start: Date
        let value: Double
        let current: Bool
        var id: Date { start }
    }

    private var monthly: Bool { period == .year }
    private var unit: Calendar.Component { monthly ? .month : .weekOfYear }

    private var buckets: [Bucket] {
        let cal = AppStore.weekCalendar
        let count = monthly ? 12 : (period == .quarter ? 13 : 8)
        guard let this = cal.dateInterval(of: unit, for: Date())?.start else { return [] }
        return (0..<count).reversed().compactMap { back in
            guard let start = cal.date(byAdding: unit, value: -back, to: this),
                  let end = cal.date(byAdding: unit, value: 1, to: start) else { return nil }
            return Bucket(start: start, value: metric.value(store.logs.filter { $0.start >= start && $0.start < end }), current: back == 0)
        }
    }

    var body: some View {
        let data = buckets
        let average = data.isEmpty ? 0 : data.reduce(0) { $0 + $1.value } / Double(data.count)
        // Beschriftung genau am Anfang der Balken, höchstens sechs.
        let step = max(1, Int((Double(data.count) / 6).rounded(.up)))
        let ticks = stride(from: 0, to: data.count, by: step).map { data[$0].start }
        Card {
            HStack {
                Text(monthly ? "Pro Monat" : "Pro Woche").font(.app(17, .semibold))
                Spacer()
                Menu {
                    Picker("Anzeigen", selection: $metric) { ForEach(Metric.allCases) { Text($0.rawValue).tag($0) } }
                } label: { Chip(text: metric.rawValue, icon: "chevron.up.chevron.down") }
            }
            Chart(data) { b in
                BarMark(x: .value("Zeit", b.start, unit: unit, calendar: AppStore.weekCalendar), y: .value(metric.rawValue, b.value), width: .ratio(0.62))
                    .foregroundStyle(b.current ? Theme.accent : Theme.secondary.opacity(0.45))
                    .cornerRadius(4)
            }
            .chartXAxis {
                AxisMarks(values: ticks) { _ in
                    AxisValueLabel(format: monthly ? Date.FormatStyle(locale: Fmt.locale).month(.abbreviated)
                                                   : Date.FormatStyle(locale: Fmt.locale).day().month(.abbreviated))
                }
            }
            .chartYAxis { quietAxis }
            .frame(height: 170)
            Text("Schnitt \(String(format: average < 10 ? "%.1f" : "%.0f", average)) \(metric.rawValue). Hervorgehoben: \(monthly ? "dieser Monat" : "diese Woche").")
                .font(.app(13)).foregroundStyle(Theme.secondary)
        }
    }
}

/// Ruhige Y-Achse für alle Kurven und Balken.
var quietAxis: some AxisContent {
    AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
        AxisGridLine().foregroundStyle(Theme.line)
        AxisValueLabel().foregroundStyle(Theme.secondary)
    }
}

/// Monatskalender mit dem Buchstaben des Trainings.
private struct CalendarCard: View {
    @EnvironmentObject private var store: AppStore
    @State private var offset = 0

    var body: some View {
        let cal = AppStore.weekCalendar
        let ref = cal.date(byAdding: .month, value: offset, to: Date()) ?? Date()
        let month = cal.dateInterval(of: .month, for: ref) ?? DateInterval(start: Date(), duration: 86400)
        let blanks = (cal.component(.weekday, from: month.start) + 5) % 7   // Montag = 0
        let days = cal.range(of: .day, in: .month, for: month.start)?.count ?? 30
        let logs = store.logs.filter { $0.start >= month.start && $0.start < month.end }
        Card {
            HStack {
                IconButton(icon: "chevron.left", label: "Voriger Monat") { offset -= 1 }
                Text(Fmt.monthFormatter.string(from: month.start)).font(.app(17, .semibold)).frame(maxWidth: .infinity)
                IconButton(icon: "chevron.right", label: "Nächster Monat") { offset += 1 }
                    .disabled(offset >= 0).opacity(offset >= 0 ? 0.35 : 1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Fmt.weekOrder, id: \.self) { d in
                    Text(Fmt.weekdayShort[d]).font(.app(13)).foregroundStyle(Theme.secondary)
                }
                ForEach(0..<(blanks + days), id: \.self) { cell in
                    if cell < blanks {
                        Color.clear.frame(height: 38)
                    } else {
                        let date = cal.date(byAdding: .day, value: cell - blanks, to: month.start) ?? month.start
                        dayCell(cell - blanks + 1, log: logs.first { cal.isDate($0.start, inSameDayAs: date) }, today: cal.isDateInToday(date))
                    }
                }
            }
            .id(offset)
            Text("\(logs.count) Training\(logs.count == 1 ? "" : "s")"
                 + (store.streakWeeks > 1 ? ", \(store.streakWeeks) Wochen am Stück" : ""))
                .font(.app(14)).foregroundStyle(Theme.secondary)
        }
    }

    private func dayCell(_ number: Int, log: WorkoutLog?, today: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return Text(log?.letter ?? "\(number)")
            .font(log == nil ? .app(15, today ? .bold : .regular) : .display(18))
            .monospacedDigit()
            .foregroundStyle(log != nil ? Theme.onAccent : (today ? .primary : Theme.secondary))
            .frame(maxWidth: .infinity).frame(height: 38)
            .background(log == nil ? Color.clear : Theme.accent, in: shape)
            .overlay { if today { shape.strokeBorder(log == nil ? Theme.accentText : Color.primary, lineWidth: 2) } }
            .accessibilityLabel(log.map { "\(number)., \($0.planName) trainiert" } ?? "\(number).")
    }
}

/// Meist trainierte Übungen im Zeitraum, mit kleiner Kurve des geschätzten Maximums.
private struct MainExercisesCard: View {
    @EnvironmentObject private var store: AppStore
    let since: Date

    private var top: [Exercise] {
        var counts: [String: Int] = [:]
        for log in store.logs where log.start >= since {
            for le in log.exercises where !le.workSets.isEmpty { counts[le.exerciseId, default: 0] += 1 }
        }
        return counts.compactMap { id, n in store.exercise(id).map { ($0, n) } }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 > b.1 }
                let ca = a.0.mechanic == .compound, cb = b.0.mechanic == .compound
                return ca == cb ? a.0.name < b.0.name : ca
            }
            .prefix(5).map(\.0)
    }

    var body: some View {
        let list = top
        Card(spacing: 6) {
            CardTitle(text: "Deine Kraft")
            Text("Geschätztes Maximum für 1 Wiederholung").font(.app(14)).foregroundStyle(Theme.secondary).padding(.bottom, 4)
            if list.isEmpty {
                Text("In diesem Zeitraum keine Übungen.").font(.app(15)).foregroundStyle(Theme.secondary)
            }
            ForEach(list) { ex in
                NavigationLink(value: ex) { row(ex) }.buttonStyle(RowButtonStyle())
            }
        }
    }

    private func row(_ ex: Exercise) -> some View {
        let h = store.history(for: ex.id)
        let recent = Array(h.suffix(10))
        let base = h.last { $0.date < since } ?? h.first
        let best = h.suffix(2).map(\.e1rm).max() ?? 0
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(ex.name).font(.app(15, .medium)).lineLimit(2).multilineTextAlignment(.leading)
                Text("\(Fmt.weight(best.rounded())) kg").font(.display(20))
            }
            Spacer(minLength: 8)
            if recent.count > 1 {
                Chart(Array(recent.enumerated()), id: \.offset) { i, p in
                    LineMark(x: .value("Training", i), y: .value("kg", p.e1rm))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Theme.accentText)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .chartXAxis(.hidden).chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 64, height: 32)
                .accessibilityHidden(true)
            }
            if let base, base.e1rm > 0, h.count >= 2 {
                ChangeBadge(percent: (best / base.e1rm - 1) * 100).frame(width: 58, alignment: .trailing)
            }
            Chevron()
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}

private struct NewRecordsCard: View {
    @EnvironmentObject private var store: AppStore
    let since: Date

    var body: some View {
        let records = store.records(since: since)
        Card {
            NavigationLink(value: StatsDest.records) {
                CardTitle(text: "Neue Bestwerte", trailing: "\(records.count)", chevron: true).contentShape(Rectangle())
            }
            .buttonStyle(RowButtonStyle())
            if records.isEmpty {
                Text("In diesem Zeitraum noch keiner. Mehr Gewicht oder mehr Wiederholungen als je zuvor erscheinen hier.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            ForEach(records.prefix(4)) { r in
                HStack(spacing: 12) {
                    ExerciseThumb(exerciseId: r.exerciseId, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.exerciseName(r.exerciseId)).font(.app(15, .medium)).lineLimit(2).multilineTextAlignment(.leading)
                        Text("\(Fmt.set(r.set.weight, r.set.reps)) · \(Fmt.shortDateFormatter.string(from: r.date))")
                            .font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                    Spacer(minLength: 0)
                    Text("\(Fmt.signed(r.gain)) kg").font(.app(15, .semibold)).monospacedDigit().foregroundStyle(Theme.accentText)
                }
            }
        }
    }
}

private struct MusclesCard: View {
    @EnvironmentObject private var store: AppStore
    let period: StatsPeriod

    var body: some View {
        let sets = Progression.setsPerMuscle(store.logs.filter { $0.start >= period.start }, custom: store.customExercises)
        let perWeek = sets.mapValues { $0 / max(1, Double(period.days) / 7) }
        let low = store.plannedSetsPerMuscle.filter { $0.value >= 5 }.keys
            .filter { (perWeek[$0] ?? 0) < 5 }
            .sorted { (perWeek[$0] ?? 0) < (perWeek[$1] ?? 0) }.prefix(3)
        Card {
            CardTitle(text: "Muskeln", trailing: "Sätze pro Woche", chevron: true)
            MuscleMapView(values: perWeek, maxValue: 16).frame(height: 250)
            if !low.isEmpty {
                Text("Kommt zu kurz: \(low.map(\.name).joined(separator: ", ")).").font(.app(14)).foregroundStyle(Theme.secondary)
            }
        }
    }
}

private struct WeightTrendCard: View {
    @EnvironmentObject private var store: AppStore
    let since: Date

    var body: some View {
        let points = store.body.filter { $0.weight != nil && $0.date >= since }.sorted { $0.date < $1.date }
        if points.count >= 2, let first = points.first?.weight, let last = points.last?.weight {
            Card {
                CardTitle(text: "Körpergewicht", trailing: "\(Fmt.signed(last - first)) kg")
                Stat(value: Fmt.weight(last), unit: "kg", label: "zuletzt", size: 30)
                WeightChart(points: points).frame(height: 130)
            }
        }
    }
}

/// Kurve des Körpergewichts (Fortschritt und Profil).
struct WeightChart: View {
    let points: [BodyEntry]

    var body: some View {
        let weights = points.compactMap(\.weight)
        let low = ((weights.min() ?? 0) - 0.5).rounded(.down), high = ((weights.max() ?? 1) + 0.5).rounded(.up)
        Chart(points) { e in
            LineMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? low))
                .interpolationMethod(.monotone).foregroundStyle(Theme.accentText)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
            PointMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? low))
                .foregroundStyle(Theme.accentText).symbolSize(28)
        }
        .chartYScale(domain: low...high)
        .chartXAxis { dateAxis }
        .chartYAxis { quietAxis }
    }
}

/// Datumsachse in Schweizer Schreibweise.
var dateAxis: some AxisContent {
    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
        AxisValueLabel(format: Date.FormatStyle(locale: Fmt.locale).day().month(.abbreviated)).foregroundStyle(Theme.secondary)
    }
}

private struct RecentWorkoutsCard: View {
    @EnvironmentObject private var store: AppStore
    @State private var showReport = false

    var body: some View {
        Card {
            NavigationLink(value: StatsDest.workouts) {
                CardTitle(text: "Letzte Trainings", trailing: "Alle \(store.logs.count)", chevron: true).contentShape(Rectangle())
            }
            .buttonStyle(RowButtonStyle())
            ForEach(store.sortedLogs.prefix(4)) { log in
                NavigationLink(value: log) { WorkoutRow(log: log) }.buttonStyle(RowButtonStyle())
            }
        }
        Button { showReport = true } label: { Label("Wochenbericht ansehen", systemImage: "doc.text") }
            .buttonStyle(SecondaryButtonStyle())
            .sheet(isPresented: $showReport) { WeeklyReportView() }
    }
}
