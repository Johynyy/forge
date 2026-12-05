import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var store: AppStore
    /// Startargument `-statsSegment N` nur für automatische Screenshots.
    @State private var segment = UserDefaults.standard.integer(forKey: "statsSegment")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HeadlineText(text: "Fortschritt", size: 36)
                        .padding(.top, 8)
                    Picker("", selection: $segment) {
                        Text("Übersicht").tag(0)
                        Text("Rekorde").tag(1)
                        Text("Muskeln").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if store.logs.isEmpty && segment != 2 {
                        EmptyProgressPreview(showMuscles: { segment = 2 })
                    } else {
                        switch segment {
                        case 0: OverviewSection()
                        case 1: RecordsSection()
                        default: MuscleSection()
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .screenBackground()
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

// MARK: Übersicht

private struct OverviewSection: View {
    @EnvironmentObject var store: AppStore

    private func logs(monthOffset: Int) -> [WorkoutLog] {
        let cal = Calendar.current
        guard let ref = cal.date(byAdding: .month, value: monthOffset, to: Date()),
              let interval = cal.dateInterval(of: .month, for: ref) else { return [] }
        return store.logs.filter { interval.contains($0.start) }
    }

    /// Übungen mit der grössten Steigerung (e1RM) in den letzten 8 Wochen.
    private var improvements: [(Exercise, Double, Double)] {
        let since = Date().addingTimeInterval(-56 * 86400)
        let ids = Set(store.logs.flatMap { $0.exercises.map(\.exerciseId) })
        return ids.compactMap { id -> (Exercise, Double, Double)? in
            let h = store.history(for: id)
            guard let ex = store.exercise(id), h.count >= 2 else { return nil }
            let baseline = h.last(where: { $0.date < since }) ?? h.first!
            let now = h.suffix(3).map(\.e1rm).max() ?? 0
            guard baseline.e1rm > 0 else { return nil }
            return (ex, (now / baseline.e1rm - 1) * 100, now)
        }
        .sorted { $0.1 > $1.1 }
    }

    @State private var showReport = false

    var body: some View {
        let this = logs(monthOffset: 0), last = logs(monthOffset: -1)
        VStack(alignment: .leading, spacing: 14) {
            Button { showReport = true } label: {
                Label("Wochenbericht ansehen", systemImage: "chart.bar.doc.horizontal")
            }
            .buttonStyle(AccentButtonStyle())
            .sheet(isPresented: $showReport) { WeeklyReportView() }

            SectionTitle(text: "Dieser Monat vs. letzter Monat")
            HStack(spacing: 12) {
                compare("Trainings", Double(this.count), Double(last.count), "")
                compare("Sätze", Double(this.reduce(0) { $0 + $1.workSetCount }), Double(last.reduce(0) { $0 + $1.workSetCount }), "")
            }
            compare("Bewegtes Gewicht", this.reduce(0) { $0 + $1.volume }, last.reduce(0) { $0 + $1.volume }, "kg")

            SectionTitle(text: "Hier bist du stärker geworden", trailing: "8 Wochen")
            let imp = improvements.prefix(8)
            if imp.isEmpty {
                Text("Trainiere jede Übung mindestens zweimal, dann erscheint hier dein Fortschritt.")
                    .font(.app(14)).foregroundStyle(.secondary)
            }
            ForEach(Array(imp), id: \.0.id) { ex, pct, now in
                NavigationLink { ExerciseStatsView(exercise: ex) } label: {
                    Card(padding: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ex.name).font(.app(16, .bold)).multilineTextAlignment(.leading)
                                Text("Max. geschätzt: \(Fmt.weight(now.rounded())) kg").font(.app(13)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            ChangeBadge(percent: pct)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            SectionTitle(text: "Verlauf")
            ForEach(store.sortedLogs.prefix(30)) { log in
                NavigationLink { WorkoutDetailView(log: log) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(log.planName).font(.app(16, .bold))
                            Text("\(Fmt.dayFormatter.string(from: log.start)) · \(Fmt.duration(log.duration))\(log.source == "watch" ? " · ⌚︎" : "")")
                                .font(.app(13)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(log.workSetCount) Sätze").font(.app(14, .bold))
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }

    private func compare(_ title: String, _ now: Double, _ before: Double, _ unit: String) -> some View {
        Card {
            SectionTitle(text: title)
            HStack(alignment: .firstTextBaseline) {
                BigNumber(value: Fmt.number(now), unit: unit, label: "Vormonat: \(Fmt.number(before))", size: 30)
                Spacer()
                if before > 0 { ChangeBadge(percent: (now / before - 1) * 100) }
            }
        }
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
