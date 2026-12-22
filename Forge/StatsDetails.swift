import Charts
import SwiftUI

// Unterseiten von „Fortschritt“.

struct AllWorkoutsView: View {
    @EnvironmentObject private var store: AppStore

    private var months: [(month: String, logs: [WorkoutLog])] {
        var result: [(month: String, logs: [WorkoutLog])] = []
        for log in store.sortedLogs {
            let name = Fmt.monthFormatter.string(from: log.start)
            if result.last?.month == name { result[result.count - 1].logs.append(log) } else { result.append((name, [log])) }
        }
        return result
    }

    var body: some View {
        Page(title: "Alle Trainings") {
            ForEach(months, id: \.month) { group in
                SectionTitle(text: group.month, trailing: "\(group.logs.count)")
                Card(padding: 8, spacing: 0) {
                    ForEach(group.logs) { log in
                        NavigationLink(value: log) {
                            HStack { WorkoutRow(log: log); Chevron() }.padding(8)
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RecordsView: View {
    @EnvironmentObject private var store: AppStore

    private struct Row: Identifiable {
        let exercise: Exercise
        let heaviest: Double
        let estimated: Double
        var id: String { exercise.id }
    }

    private var rows: [Row] {
        store.trainedExerciseIds.compactMap { id in
            guard let ex = store.exercise(id) else { return nil }
            let h = store.history(for: id)
            return Row(exercise: ex, heaviest: h.map(\.maxWeight).max() ?? 0, estimated: h.map(\.e1rm).max() ?? 0)
        }
        .sorted { $0.exercise.name.localizedCompare($1.exercise.name) == .orderedAscending }
    }

    var body: some View {
        let rows = rows
        Page(title: "Bestwerte", subtitle: "\(rows.count) Übungen") {
            if rows.isEmpty {
                EmptyState(icon: "trophy", title: "Noch keine Bestwerte", text: "Sie entstehen mit deinem ersten Training.")
            } else {
                Card(padding: 8, spacing: 0) {
                    ForEach(rows) { r in
                        NavigationLink(value: r.exercise) {
                            HStack(spacing: 12) {
                                ExerciseThumb(exerciseId: r.exercise.id, size: 48)
                                Text(r.exercise.name).font(.app(16, .medium)).multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 0) {
                                    Text("\(Fmt.weight(r.heaviest)) kg").font(.display(22))
                                    Text("Max. ca. \(Fmt.weight(r.estimated.rounded()))").font(.app(13)).foregroundStyle(Theme.secondary)
                                }
                                Chevron()
                            }
                            .padding(8).contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ExerciseStatsView: View {
    @EnvironmentObject private var store: AppStore
    let exercise: Exercise
    @State private var estimated = true
    @State private var info: Exercise?

    var body: some View {
        let h = store.history(for: exercise.id)
        Page(title: exercise.name) {
            Card(spacing: 16) {
                HStack {
                    Stat(value: Fmt.weight(h.map(\.maxWeight).max() ?? 0), unit: "kg", label: "Schwerstes Gewicht", size: 34)
                    Stat(value: Fmt.weight((h.map(\.e1rm).max() ?? 0).rounded()), unit: "kg", label: "Geschätztes Maximum", size: 34)
                }
                ChoiceRow(options: [(true, "Maximum"), (false, "Gewicht")], selection: estimated, height: 44) { estimated = $0 }
                Chart(h) { p in
                    let v = estimated ? p.e1rm : p.maxWeight
                    LineMark(x: .value("Datum", p.date), y: .value("kg", v))
                        .interpolationMethod(.monotone).foregroundStyle(Theme.accentText)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    PointMark(x: .value("Datum", p.date), y: .value("kg", v)).foregroundStyle(Theme.accentText).symbolSize(36)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis { dateAxis }
                .chartYAxis { quietAxis }
                .frame(height: 220)
                Text("Das geschätzte Maximum rechnet Gewicht und Wiederholungen zusammen. So siehst du auch Fortschritt, wenn du mit gleichem Gewicht mehr Wiederholungen schaffst.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            Card(spacing: 10) {
                CardTitle(text: "Alle Trainings", trailing: "\(h.count)")
                ForEach(h.reversed()) { p in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(Fmt.shortDateFormatter.string(from: p.date)).font(.app(15)).foregroundStyle(Theme.secondary)
                            .frame(width: 72, alignment: .leading)
                        Text(Fmt.sets(p.sets)).font(.app(15, .medium)).monospacedDigit()
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Ausführung") { info = exercise } } }
        .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
    }
}

struct WorkoutDetailView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog
    @State private var confirmDelete = false

    private var feeling: String? {
        switch log.feeling {
        case "leicht": return "Zu leicht"
        case "passt": return "Genau richtig"
        case "schwer": return "Zu schwer"
        default: return nil
        }
    }

    private var dayType: String? {
        switch log.readiness {
        case "leicht": return "Leichter Tag"
        case "deload": return "Lockere Woche"
        default: return nil
        }
    }

    var body: some View {
        Page(title: log.planName, subtitle: Fmt.longDayFormatter.string(from: log.start)) {
            Card(spacing: 14) {
                HStack {
                    Stat(value: Fmt.duration(log.duration), label: "Dauer")
                    Stat(value: "\(log.workSetCount)", label: "Sätze")
                    Stat(value: Fmt.number(log.volume), unit: "kg", label: "bewegt")
                }
                if log.avgHeartRate != nil || log.activeEnergy != nil {
                    HStack {
                        Stat(value: log.avgHeartRate.map { "\(Int($0))" } ?? "–", label: "Ø Puls")
                        Stat(value: log.maxHeartRate.map { "\(Int($0))" } ?? "–", label: "Höchster")
                        Stat(value: log.activeEnergy.map { Fmt.number($0) } ?? "–", unit: "kcal", label: "aktiv")
                    }
                }
                if let feeling { ValueRow(label: "Gefühl", value: feeling) }
                if let dayType { ValueRow(label: "Art", value: dayType) }
            }
            ForEach(log.exercises) { le in
                Card(spacing: 8) {
                    HStack(spacing: 12) {
                        ExerciseThumb(exerciseId: le.exerciseId, size: 44)
                        Text(store.exerciseName(le.exerciseId)).font(.app(16, .semibold))
                    }
                    ForEach(Array(le.sets.enumerated()), id: \.element.id) { i, s in
                        HStack {
                            Text(s.type == .normal ? "Satz \(le.sets.prefix(i + 1).filter { $0.type == .normal }.count)" : s.type.name)
                                .font(.app(15)).foregroundStyle(Theme.secondary)
                            Spacer()
                            if let r = s.rir {
                                Text(r == 0 ? "bis zum Versagen" : "\(r) übrig").font(.app(14)).foregroundStyle(Theme.secondary)
                            }
                            Text(Fmt.set(s.weight, s.reps)).font(.app(16, .semibold)).monospacedDigit()
                        }
                    }
                }
            }
            Button("Training löschen") { confirmDelete = true }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.danger)).padding(.top, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Dieses Training löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { store.deleteLog(log); dismiss() }
        } message: {
            Text("Gewichte und Bestwerte aus diesem Training verschwinden auch.")
        }
    }
}

struct MuscleStatsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var days = 7
    @State private var planned: Bool?

    var body: some View {
        let showPlan = planned ?? store.logs.isEmpty
        let since = Date().addingTimeInterval(-Double(days) * 86400)
        let perWeek = showPlan ? store.plannedSetsPerMuscle
            : Progression.setsPerMuscle(store.logs.filter { $0.start >= since }, custom: store.customExercises).mapValues { $0 / (Double(days) / 7) }
        Page(title: "Muskeln", subtitle: "Sätze pro Woche") {
            ChoiceRow(options: [(false, "Gemacht"), (true, "Laut Plan")], selection: showPlan, height: 44) { planned = $0 }
            if !showPlan {
                ChoiceRow(options: [(7, "7 Tage"), (30, "30 Tage"), (90, "90 Tage")], selection: days, height: 44) { days = $0 }
            }
            Card { MuscleMapView(values: perWeek, maxValue: 16).frame(height: 380) }
            Card(spacing: 14) {
                ForEach(Muscle.allCases.sorted { (perWeek[$0] ?? 0) > (perWeek[$1] ?? 0) }) { m in
                    let v = perWeek[m] ?? 0
                    VStack(spacing: 6) {
                        HStack {
                            Text(m.name).font(.app(15, .medium))
                            Spacer()
                            Text(Fmt.weight((v * 2).rounded() / 2)).font(.app(15, .semibold)).monospacedDigit()
                        }
                        ProgressTrack(value: v / 20, color: v >= 10 ? Theme.accent : Theme.secondary.opacity(0.6), height: 6)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text("Grün ab 10 Sätzen pro Woche. Für die meisten sind 10 bis 20 Sätze ideal zum Aufbauen, am Anfang reichen auch weniger. Ein Muskel, der nur mithilft, zählt einen halben Satz.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
