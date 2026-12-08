import SwiftUI
import Charts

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
        case .week: return "vs. Woche davor"
        case .month: return "vs. 30 Tage davor"
        case .quarter: return "vs. 3 Monate davor"
        case .year: return "vs. Jahr davor"
        }
    }
}

enum StatsDest: Hashable {
    case muscles, records, workouts
}

struct StatsView: View {
    @EnvironmentObject var store: AppStore
    @State private var path = NavigationPath()
    @State private var period: StatsPeriod = .month

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeadlineText(text: "Fortschritt", size: 36)
                        .padding(.top, 8)
                    if store.logs.isEmpty {
                        EmptyProgressPreview(showMuscles: { path.append(StatsDest.muscles) })
                    } else {
                        Picker("Zeitraum", selection: $period) {
                            ForEach(StatsPeriod.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        DashboardView(period: period)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationDestination(for: StatsDest.self) { dest in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch dest {
                        case .muscles:
                            HeadlineText(text: "Muskeln", size: 30)
                            MuscleSection()
                        case .records:
                            HeadlineText(text: "Rekorde", size: 30)
                            RecordsSection()
                        case .workouts:
                            HeadlineText(text: "Alle Trainings", size: 30)
                            WorkoutListSection(limit: nil)
                        }
                    }
                    .padding(20)
                }
                .screenBackground()
            }
            .onAppear {
                // Startargument `-statsSegment 2` nur für automatische Screenshots: direkt Muskeln öffnen.
                if UserDefaults.standard.integer(forKey: "statsSegment") == 2 && path.isEmpty {
                    path.append(StatsDest.muscles)
                }
            }
        }
    }
}

/// Vorschau, solange noch kein Training gespeichert ist.
private struct EmptyProgressPreview: View {
    @EnvironmentObject var store: AppStore
    var showMuscles: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 46, height: 46)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Noch keine Trainings").font(.app(17, .bold))
                        Text("Nach deinem ersten Training siehst du hier Rekorde, Kurven und wo du stärker wirst.")
                            .font(.app(13)).foregroundStyle(.secondary)
                    }
                }
            }

            Button(action: showMuscles) {
                Card {
                    HStack {
                        SectionTitle(text: "So trainiert dein Plan pro Woche")
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary).padding(.top, 8)
                    }
                    MuscleMapView(values: store.plannedSetsPerMuscle, maxValue: 16)
                        .frame(height: 300)
                    Text("Je dunkler das Rot, desto mehr Sätze. Fokus deines Plans: \(focusRegions).")
                        .font(.app(13)).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Card {
                SectionTitle(text: "So wirst du stärker")
                tip("1", "Gewicht und Wiederholungen bei jedem Satz eintragen, auf der Uhr oder dem Handy.")
                tip("2", "Schaffst du in allen Sätzen das obere Ende (z. B. 12), schlägt FORGE beim nächsten Mal mehr Gewicht vor.")
                tip("3", "Hier siehst du dann pro Übung eine Kurve, wie dein Maximum steigt.")
            }
        }
    }

    /// Die drei Körperbereiche mit den meisten geplanten Sätzen.
    private var focusRegions: String {
        var byRegion: [MuscleRegion: Double] = [:]
        for (m, v) in store.plannedSetsPerMuscle { byRegion[m.region, default: 0] += v }
        return byRegion.sorted { $0.value > $1.value }.prefix(3).map(\.key.name).joined(separator: ", ")
    }

    private func tip(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(n).font(.app(14, .heavy, italic: true))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 26, height: 26)
                .background(Theme.accent, in: Circle())
            Text(text).font(.app(14)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: Übersicht (Dashboard)

private struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    let period: StatsPeriod
    @State private var metric = 0
    @State private var showReport = false

    private var now: Date { Date() }
    private func logs(_ from: Date, _ to: Date) -> [WorkoutLog] { store.logs.filter { $0.start >= from && $0.start < to } }

    var body: some View {
        let n = TimeInterval(period.days) * 86400
        let current = logs(now.addingTimeInterval(-n), now.addingTimeInterval(1))
        let previous = logs(now.addingTimeInterval(-2 * n), now.addingTimeInterval(-n))
        let since = now.addingTimeInterval(-n)

        VStack(alignment: .leading, spacing: 16) {
            // 1. Kennzahlen mit Vergleich
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                tile("Trainings", "\(current.count)", "", Double(current.count), Double(previous.count))
                tile("Zeit", hours(current), "h", current.reduce(0) { $0 + $1.duration }, previous.reduce(0) { $0 + $1.duration })
                tile("Sätze", "\(current.reduce(0) { $0 + $1.workSetCount })", "",
                     Double(current.reduce(0) { $0 + $1.workSetCount }), Double(previous.reduce(0) { $0 + $1.workSetCount }))
                tile("Bewegt", tons(current), "t", current.reduce(0) { $0 + $1.volume }, previous.reduce(0) { $0 + $1.volume })
            }
            Text(period.compareText).font(.app(12)).foregroundStyle(.secondary)

            // 2. Verlauf pro Woche / Monat
            TrendChartCard(period: period, metric: $metric)

            // 3. Kalender + Serie
            CalendarCard()

            // 4. Hauptübungen mit Mini-Kurve
            MainExercisesCard(since: since)

            // 5. Neue Rekorde
            NewRecordsCard(since: since)

            // 6. Muskeln kompakt
            NavigationLink(value: StatsDest.muscles) {
                MusclesCompactCard(since: since, days: period.days)
            }
            .buttonStyle(.plain)

            // 7. Körpergewicht
            WeightTrendCard(since: since)

            // 8. Wochenbericht + Verlauf
            Button { showReport = true } label: {
                Label("Wochenbericht ansehen", systemImage: "chart.bar.doc.horizontal")
            }
            .buttonStyle(OutlineButtonStyle())
            .sheet(isPresented: $showReport) { WeeklyReportView() }

            HStack {
                SectionTitle(text: "Letzte Trainings")
                NavigationLink(value: StatsDest.workouts) {
                    Text("Alle").font(.app(13, .bold))
                }
            }
            WorkoutListSection(limit: 5)
        }
    }

    private func hours(_ l: [WorkoutLog]) -> String {
        String(format: "%.1f", l.reduce(0) { $0 + $1.duration } / 3600)
    }
    private func tons(_ l: [WorkoutLog]) -> String {
        String(format: "%.1f", l.reduce(0) { $0 + $1.volume } / 1000)
    }

    private func tile(_ title: String, _ value: String, _ unit: String, _ now: Double, _ before: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.app(11, .bold)).tracking(1).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.app(28, .heavy, italic: true)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.app(13, .bold)).foregroundStyle(.secondary)
            }
            if before > 0 {
                ChangeBadge(percent: (now / before - 1) * 100)
            } else {
                Text(now > 0 ? "Neu" : "–").font(.app(12, .bold)).foregroundStyle(.secondary).frame(height: 22)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(radius: 18)
    }
}

/// Balken pro Woche (beim Jahr pro Monat), aktuelle Woche hervorgehoben.
private struct TrendChartCard: View {
    @EnvironmentObject var store: AppStore
    let period: StatsPeriod
    @Binding var metric: Int

    private struct Bucket: Identifiable {
        let id = UUID()
        let start: Date
        let value: Double
        let isCurrent: Bool
    }

    private var monthly: Bool { period == .year }

    private var buckets: [Bucket] {
        let cal = AppStore.weekCalendar
        let unit: Calendar.Component = monthly ? .month : .weekOfYear
        let count = monthly ? 12 : (period == .quarter ? 13 : 8)
        guard let thisStart = cal.dateInterval(of: unit, for: Date())?.start else { return [] }
        return (0..<count).reversed().compactMap { back in
            guard let start = cal.date(byAdding: unit, value: -back, to: thisStart),
                  let end = cal.date(byAdding: unit, value: 1, to: start) else { return nil }
            let l = store.logs.filter { $0.start >= start && $0.start < end }
            let v: Double
            switch metric {
            case 1: v = Double(l.reduce(0) { $0 + $1.workSetCount })
            case 2: v = l.reduce(0) { $0 + $1.volume } / 1000
            case 3: v = l.reduce(0) { $0 + $1.duration } / 3600
            default: v = Double(l.count)
            }
            return Bucket(start: start, value: v, isCurrent: back == 0)
        }
    }

    private var unitText: String { ["Trainings", "Sätze", "Tonnen", "Stunden"][metric] }

    var body: some View {
        let data = buckets
        let avg = data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
        Card {
            HStack {
                SectionTitle(text: monthly ? "Pro Monat" : "Pro Woche")
                Spacer()
                Menu {
                    Picker("", selection: $metric) {
                        Text("Trainings").tag(0)
                        Text("Sätze").tag(1)
                        Text("Bewegtes Gewicht").tag(2)
                        Text("Dauer").tag(3)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(unitText).font(.app(13, .bold))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .bold))
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .foregroundStyle(.primary)
            }
            Chart {
                ForEach(data) { b in
                    BarMark(x: .value("Zeit", b.start, unit: monthly ? .month : .weekOfYear),
                            y: .value(unitText, b.value))
                        .foregroundStyle(b.isCurrent ? Theme.accent : Color.primary.opacity(0.35))
                        .cornerRadius(5)
                }
                if avg > 0 {
                    RuleMark(y: .value("Schnitt", avg))
                        .foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: monthly ? 6 : 4)) { _ in
                    AxisValueLabel(format: monthly ? .dateTime.month(.abbreviated) : .dateTime.day().month(.defaultDigits))
                }
            }
            .frame(height: 170)
            Text("Gestrichelt: Schnitt \(String(format: metric >= 2 ? "%.1f" : "%.0f", avg)) \(unitText). Grün: \(monthly ? "dieser Monat" : "diese Woche").")
                .font(.app(12)).foregroundStyle(.secondary)
        }
    }
}

/// Monatskalender: an welchen Tagen trainiert wurde (in der Farbe des Plans), plus Serie.
private struct CalendarCard: View {
    @EnvironmentObject var store: AppStore
    @State private var monthOffset = 0

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_CH")
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    var body: some View {
        let cal = AppStore.weekCalendar
        let ref = cal.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
        let month = cal.dateInterval(of: .month, for: ref) ?? DateInterval(start: Date(), duration: 86400)
        let firstWeekday = (cal.component(.weekday, from: month.start) + 5) % 7   // Mo = 0
        let dayCount = cal.range(of: .day, in: .month, for: month.start)?.count ?? 30
        let monthLogs = store.logs.filter { month.contains($0.start) }

        Card {
            HStack {
                Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(Self.monthFormatter.string(from: month.start)).font(.app(16, .bold))
                Spacer()
                Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(monthOffset >= 0).opacity(monthOffset >= 0 ? 0.3 : 1)
            }
            .foregroundStyle(.primary)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(["M", "D", "M", "D", "F", "S", "S"].indices, id: \.self) { i in
                    Text(["M", "D", "M", "D", "F", "S", "S"][i]).font(.app(11, .bold)).foregroundStyle(.secondary)
                }
                ForEach(0..<(firstWeekday + dayCount), id: \.self) { cell in
                    if cell < firstWeekday {
                        Color.clear.frame(height: 30)
                    } else {
                        let dayNr = cell - firstWeekday + 1
                        let date = cal.date(byAdding: .day, value: dayNr - 1, to: month.start) ?? month.start
                        let log = monthLogs.first { cal.isDate($0.start, inSameDayAs: date) }
                        let isToday = cal.isDateInToday(date)
                        Text("\(dayNr)")
                            .font(.app(12, .bold))
                            .foregroundStyle(log != nil ? PlanPalette.onColor(store.planIndex(log?.planId)) : (isToday ? .primary : .secondary))
                            .frame(maxWidth: .infinity).frame(height: 30)
                            .background {
                                if log != nil {
                                    Circle().fill(PlanPalette.color(store.planIndex(log?.planId)))
                                } else if isToday {
                                    Circle().stroke(Color.primary, lineWidth: 1.5)
                                }
                            }
                    }
                }
            }
            HStack {
                Label("\(monthLogs.count) Trainings", systemImage: "dumbbell.fill").font(.app(13, .bold))
                Spacer()
                Label("\(store.streakWeeks) Wochen am Stück", systemImage: "flame.fill").font(.app(13, .bold))
            }
            .foregroundStyle(.secondary)
        }
    }
}

/// Die meist trainierten Übungen im Zeitraum, mit Mini-Kurve des geschätzten Maximums.
private struct MainExercisesCard: View {
    @EnvironmentObject var store: AppStore
    let since: Date

    var body: some View {
        var counts: [String: Int] = [:]
        for log in store.logs where log.start >= since {
            for le in log.exercises where !le.workSets.isEmpty { counts[le.exerciseId, default: 0] += 1 }
        }
        let top = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(5).map(\.key)
        return Card {
            SectionTitle(text: "Deine Hauptübungen", trailing: "Max. geschätzt")
            if top.isEmpty {
                Text("In diesem Zeitraum noch keine Übungen.").font(.app(14)).foregroundStyle(.secondary)
            }
            ForEach(top, id: \.self) { id in
                if let ex = store.exercise(id) {
                    row(ex)
                    if id != top.last { Divider() }
                }
            }
        }
    }

    private func row(_ ex: Exercise) -> some View {
        let h = store.history(for: ex.id)
        let recent = Array(h.suffix(10))
        let baseline = h.last(where: { $0.date < since }) ?? h.first
        let nowBest = h.suffix(2).map(\.e1rm).max() ?? 0
        var pct: Double? = nil
        if let b = baseline, b.e1rm > 0, h.count >= 2 { pct = (nowBest / b.e1rm - 1) * 100 }
        return NavigationLink { ExerciseStatsView(exercise: ex) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(ex.name).font(.app(15, .bold)).lineLimit(1).multilineTextAlignment(.leading)
                    Text("\(Fmt.weight(nowBest.rounded())) kg").font(.app(13)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Chart {
                    ForEach(Array(recent.enumerated()), id: \.offset) { i, p in
                        LineMark(x: .value("i", i), y: .value("kg", p.e1rm))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Theme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 70, height: 30)
                if let pct { ChangeBadge(percent: pct) }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}

/// Neue persönliche Rekorde (geschätztes Maximum höher als je zuvor).
private struct NewRecordsCard: View {
    @EnvironmentObject var store: AppStore
    let since: Date

    private struct PR: Identifiable {
        let id = UUID()
        let exercise: Exercise
        let date: Date
        let set: LoggedSet
        let gain: Double
    }

    private var records: [PR] {
        let ids = Set(store.logs.flatMap { $0.exercises.map(\.exerciseId) })
        var result: [PR] = []
        for id in ids {
            guard let ex = store.exercise(id) else { continue }
            var best = 0.0
            for p in store.history(for: id) {
                if best > 0 && p.e1rm > best && p.date >= since,
                   let top = p.sets.max(by: { Progression.e1RM(weight: $0.weight, reps: $0.reps) < Progression.e1RM(weight: $1.weight, reps: $1.reps) }) {
                    result.append(PR(exercise: ex, date: p.date, set: top, gain: p.e1rm - best))
                }
                best = max(best, p.e1rm)
            }
        }
        return result.sorted { $0.date > $1.date }
    }

    var body: some View {
        let prs = records
        Card {
            HStack {
                SectionTitle(text: "Neue Rekorde", trailing: nil)
                Spacer()
                Text("\(prs.count)").font(.app(13, .bold)).foregroundStyle(.secondary)
                NavigationLink(value: StatsDest.records) { Text("Alle").font(.app(13, .bold)) }
            }
            if prs.isEmpty {
                Text("Noch kein neuer Rekord in diesem Zeitraum. Schaffst du mehr Wiederholungen oder Gewicht als je zuvor, erscheint er hier.")
                    .font(.app(13)).foregroundStyle(.secondary)
            }
            ForEach(prs.prefix(5)) { pr in
                HStack(spacing: 12) {
                    Image(systemName: "trophy.fill").foregroundStyle(Theme.onAccent)
                        .frame(width: 32, height: 32)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pr.exercise.name).font(.app(15, .bold)).lineLimit(1)
                        Text("\(Fmt.weight(pr.set.weight)) kg × \(pr.set.reps) · \(Fmt.dayFormatter.string(from: pr.date))")
                            .font(.app(12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("+\(Fmt.weight(pr.gain.rounded())) kg").font(.app(13, .bold)).foregroundStyle(Theme.accent)
                }
            }
        }
    }
}

/// Körperbild klein + was zu wenig trainiert wurde.
private struct MusclesCompactCard: View {
    @EnvironmentObject var store: AppStore
    let since: Date
    let days: Int

    var body: some View {
        let values = Progression.setsPerMuscle(store.logs.filter { $0.start >= since }, custom: store.customExercises)
        let perWeek = values.mapValues { $0 / max(1, Double(days) / 7) }
        let planned = store.plannedSetsPerMuscle.filter { $0.value > 0 }.map(\.key)
        let low = planned.filter { (perWeek[$0] ?? 0) < 10 }.sorted { (perWeek[$0] ?? 0) < (perWeek[$1] ?? 0) }.prefix(3)
        let topMuscles = perWeek.sorted { $0.value > $1.value }.prefix(3).map(\.key.name)
        return Card {
            HStack {
                SectionTitle(text: "Muskeln", trailing: "Sätze pro Woche")
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            }
            MuscleMapView(values: perWeek, maxValue: 16)
                .frame(height: 230)
            if !topMuscles.isEmpty {
                Text("Am meisten: \(topMuscles.joined(separator: ", "))").font(.app(13, .bold))
            }
            if !low.isEmpty {
                Text("Unter 10 Sätzen: " + low.map { "\($0.name) (\(String(format: "%.0f", perWeek[$0] ?? 0)))" }.joined(separator: ", "))
                    .font(.app(13)).foregroundStyle(.secondary)
            }
        }
    }
}

/// Gewichtsverlauf im Zeitraum.
private struct WeightTrendCard: View {
    @EnvironmentObject var store: AppStore
    let since: Date

    var body: some View {
        let pts = store.body.filter { $0.weight != nil && $0.date >= since }.sorted { $0.date < $1.date }
        if pts.count >= 2, let first = pts.first?.weight, let last = pts.last?.weight {
            Card {
                SectionTitle(text: "Körpergewicht")
                HStack(alignment: .firstTextBaseline) {
                    BigNumber(value: Fmt.weight(last), unit: "kg", size: 28)
                    Spacer()
                    let diff = last - first
                    Text("\(diff >= 0 ? "+" : "")\(String(format: "%.1f", diff)) kg")
                        .font(.app(14, .bold)).foregroundStyle(diff >= 0 ? Theme.accent : .secondary)
                }
                Chart {
                    ForEach(pts) { e in
                        LineMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Color.primary)
                        PointMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                            .foregroundStyle(Theme.accent).symbolSize(30)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 120)
            }
        }
    }
}

/// Liste der Trainings (neueste zuerst).
private struct WorkoutListSection: View {
    @EnvironmentObject var store: AppStore
    let limit: Int?

    var body: some View {
        let list = limit.map { Array(store.sortedLogs.prefix($0)) } ?? store.sortedLogs
        VStack(spacing: 0) {
            ForEach(list) { log in
                NavigationLink { WorkoutDetailView(log: log) } label: {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 3).fill(PlanPalette.color(store.planIndex(log.planId))).frame(width: 5, height: 36)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(log.planName).font(.app(16, .bold))
                            Text("\(Fmt.dayFormatter.string(from: log.start)) · \(Fmt.duration(log.duration))\(log.avgHeartRate.map { " · ♥︎ \(Int($0))" } ?? "")")
                                .font(.app(13)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(log.workSetCount) Sätze").font(.app(14, .bold))
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                if log.id != list.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 14)
        .cardStyle()
    }
}

// MARK: Rekorde

private struct RecordsSection: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let ids = Set(store.logs.flatMap { $0.exercises.map(\.exerciseId) })
        let rows: [(Exercise, Double, Double)] = ids.compactMap { id in
            guard let ex = store.exercise(id) else { return nil }
            let h = store.history(for: id)
            return (ex, h.map(\.maxWeight).max() ?? 0, h.map(\.e1rm).max() ?? 0)
        }
        .sorted { $0.0.name < $1.0.name }

        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Persönliche Rekorde", trailing: "\(rows.count) Übungen")
            ForEach(rows, id: \.0.id) { ex, maxW, best in
                NavigationLink { ExerciseStatsView(exercise: ex) } label: {
                    Card(padding: 14) {
                        HStack {
                            Text(ex.name).font(.app(16, .bold)).multilineTextAlignment(.leading)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(Fmt.weight(maxW)) kg").font(.app(18, .heavy, italic: true))
                                Text("1RM ≈ \(Fmt.weight(best.rounded())) kg").font(.app(12)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ExerciseStatsView: View {
    @EnvironmentObject var store: AppStore
    let exercise: Exercise
    @State private var metric = 0

    var body: some View {
        let h = store.history(for: exercise.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HeadlineText(text: exercise.name, size: 28)
                HStack(spacing: 12) {
                    Card { BigNumber(value: Fmt.weight(h.map(\.maxWeight).max() ?? 0), unit: "kg", label: "Schwerstes Gewicht", size: 28) }
                    Card { BigNumber(value: Fmt.weight((h.map(\.e1rm).max() ?? 0).rounded()), unit: "kg", label: "Max. 1 Wdh. (geschätzt)", size: 28) }
                }
                Picker("", selection: $metric) {
                    Text("Geschätztes Maximum").tag(0)
                    Text("Schwerstes Gewicht").tag(1)
                }
                .pickerStyle(.segmented)
                Card {
                    Chart {
                        ForEach(Array(h.enumerated()), id: \.offset) { _, p in
                            let v = metric == 0 ? p.e1rm : p.maxWeight
                            LineMark(x: .value("Datum", p.date), y: .value("kg", v))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Color.primary)
                                .lineStyle(StrokeStyle(lineWidth: 3))
                            PointMark(x: .value("Datum", p.date), y: .value("kg", v))
                                .foregroundStyle(Theme.accent)
                                .symbolSize(60)
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 220)
                }
                Text("„Geschätztes Maximum“ rechnet Gewicht und Wiederholungen zusammen. So siehst du Fortschritt auch, wenn du mit gleichem Gewicht mehr Wiederholungen schaffst.")
                    .font(.app(13)).foregroundStyle(.secondary)

                SectionTitle(text: "Alle Einheiten")
                ForEach(Array(h.reversed().enumerated()), id: \.offset) { _, p in
                    HStack(alignment: .top) {
                        Text(Fmt.dayFormatter.string(from: p.date)).font(.app(14, .bold)).frame(width: 110, alignment: .leading)
                        Text(p.sets.map { "\(Fmt.weight($0.weight))×\($0.reps)" }.joined(separator: "  "))
                            .font(.app(14)).foregroundStyle(.secondary)
                    }
                    Divider()
                }
            }
            .padding(20)
        }
        .screenBackground()
    }
}

struct WorkoutDetailView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(Fmt.dayFormatter.string(from: log.start).uppercased()).font(.app(13, .bold)).foregroundStyle(.secondary)
                HeadlineText(text: log.planName, size: 32)
                HStack(spacing: 12) {
                    Card { BigNumber(value: Fmt.duration(log.duration), unit: "", label: "Dauer", size: 24) }
                    Card { BigNumber(value: Fmt.number(log.volume), unit: "kg", label: "Bewegt", size: 24) }
                }
                if log.avgHeartRate != nil || log.activeEnergy != nil {
                    HStack(spacing: 12) {
                        if let hr = log.avgHeartRate {
                            Card { BigNumber(value: "\(Int(hr))", unit: "bpm", label: "Ø Puls\(log.maxHeartRate.map { " · max \(Int($0))" } ?? "")", size: 24) }
                        }
                        if let kcal = log.activeEnergy {
                            Card { BigNumber(value: Fmt.number(kcal), unit: "kcal", label: "Aktiv verbrannt", size: 24) }
                        }
                    }
                }
                ForEach(log.exercises) { le in
                    Card(padding: 14) {
                        Text(store.exercise(le.exerciseId)?.name ?? le.exerciseId).font(.app(16, .bold))
                        ForEach(Array(le.sets.enumerated()), id: \.offset) { _, s in
                            HStack {
                                Text(s.type == .normal ? "•" : s.type.short).frame(width: 18).foregroundStyle(.secondary)
                                Text("\(Fmt.weight(s.weight)) kg × \(s.reps)").font(.app(15))
                                if let r = s.rir { Text(r == 0 ? "Versagen" : "\(r) im Tank").font(.app(12)).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
                Button("Training löschen", role: .destructive) { store.deleteLog(log); dismiss() }
                    .font(.app(15))
                    .padding(.top, 10)
            }
            .padding(20)
        }
        .screenBackground()
    }
}

// MARK: Muskeln

private struct MuscleSection: View {
    @EnvironmentObject var store: AppStore
    @State private var days = 7
    @State private var planned: Bool? = nil

    var body: some View {
        let showPlanned = planned ?? store.logs.isEmpty
        let since = Date().addingTimeInterval(-Double(days) * 86400)
        let values = Progression.setsPerMuscle(store.logs.filter { $0.start >= since }, custom: store.customExercises)
        let weeks = Double(days) / 7
        let perWeek = showPlanned ? store.plannedSetsPerMuscle : values.mapValues { $0 / weeks }
        VStack(alignment: .leading, spacing: 14) {
            Picker("", selection: Binding(get: { showPlanned }, set: { planned = $0 })) {
                Text("Gemacht").tag(false)
                Text("Laut Plan").tag(true)
            }
            .pickerStyle(.segmented)
            if !showPlanned {
                Picker("", selection: $days) {
                    Text("7 Tage").tag(7)
                    Text("30 Tage").tag(30)
                    Text("90 Tage").tag(90)
                }
                .pickerStyle(.segmented)
            } else {
                Text("Wenn du jeden Plan einmal pro Woche machst.").font(.app(13)).foregroundStyle(.secondary)
            }
            Card {
                MuscleMapView(values: perWeek, maxValue: 16)
                    .frame(height: 380)
            }
            SectionTitle(text: "Sätze pro Woche", trailing: "Ziel für Aufbau: 10–20")
            ForEach(Muscle.allCases.sorted { (perWeek[$0] ?? 0) > (perWeek[$1] ?? 0) }) { m in
                let v = perWeek[m] ?? 0
                HStack {
                    Text(m.name).font(.app(14, .bold)).frame(width: 150, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.08))
                            Capsule().fill(v >= 10 ? Theme.accent : Color.primary.opacity(0.45))
                                .frame(width: geo.size.width * min(1, v / 20))
                        }
                    }
                    .frame(height: 10)
                    Text(String(format: "%.1f", v)).font(.app(13, .bold)).monospacedDigit().frame(width: 38, alignment: .trailing)
                }
            }
            Text("Hauptmuskel zählt 1 Satz, unterstützender Muskel ½ Satz. Grün ab 10 Sätzen pro Woche: ab da wächst ein Muskel bei den meisten Menschen gut.")
                .font(.app(12)).foregroundStyle(.secondary)
        }
    }
}
