import SwiftUI
import WatchKit

struct WorkoutContainerView: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var workout: WorkoutManager
    @ObservedObject var model: WorkoutSessionModel
    var onFinish: (WorkoutLog) -> Void
    @State private var page = 1

    var body: some View {
        TabView(selection: $page) {
            MetricsPage(model: model, onEnd: end, onDiscard: discard).tag(0)
            Group {
                if model.restEnd != nil {
                    RestPage(model: model)
                } else {
                    CurrentSetPage(model: model, onAllDone: { page = 0 })
                }
            }
            .tag(1)
            ExerciseListPage(model: model, onSelect: { page = 1 }).tag(2)
        }
        .tabViewStyle(.page)
        .navigationBarBackButtonHidden(true)
        .task(id: model.restEnd) {
            // Am Ende der Pause vibrieren.
            guard let end = model.restEnd else { return }
            let wait = end.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard !Task.isCancelled, model.restEnd == end else { return }
            WKInterfaceDevice.current().play(.notification)
            try? await Task.sleep(nanoseconds: 600_000_000)
            WKInterfaceDevice.current().play(.notification)
            model.skipRest()
        }
    }

    private func end() {
        let log = model.makeLog(end: Date(),
                                avgHR: workout.averageHeartRate > 0 ? workout.averageHeartRate : nil,
                                maxHR: workout.maxHeartRate > 0 ? workout.maxHeartRate : nil,
                                energy: workout.activeEnergy > 0 ? workout.activeEnergy : nil,
                                source: "watch")
        workout.end {
            if !log.exercises.isEmpty { store.finish(log) }
            onFinish(log)
        }
    }

    private func discard() {
        workout.discard()
        onFinish(model.makeLog(end: Date(), avgHR: nil, maxHR: nil, energy: nil, source: "watch"))
    }
}

// MARK: - Aktueller Satz

private enum EditField { case weight, reps }

struct CurrentSetPage: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var workout: WorkoutManager
    @ObservedObject var model: WorkoutSessionModel
    var onAllDone: () -> Void
    @State private var field: EditField = .weight
    @State private var crown: Double = 0
    @State private var showInfo = false

    var body: some View {
        if let ex = model.current, let set = model.currentDraftSet, !model.isFinished {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Button { showInfo = true } label: {
                        Text(ex.name).font(.app(15, .bold)).lineLimit(2).multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 2)
                    HStack(spacing: 2) {
                        Image(systemName: "heart.fill").font(.system(size: 10)).foregroundStyle(Theme.heart)
                        Text(workout.heartRate > 0 ? "\(Int(workout.heartRate))" : "--").font(.app(13, .bold)).monospacedDigit()
                    }
                }
                Text(setLabel(ex, set)).font(.app(12, .bold)).foregroundStyle(Theme.accent)

                HStack(spacing: 6) {
                    valueBox(Fmt.weight(set.weight), "kg", .weight)
                    valueBox("\(set.reps)", "Wdh", .reps)
                }
                .focusable(true)
                .digitalCrownRotation($crown, from: 0, through: field == .weight ? 500 : 100,
                                      by: field == .weight ? ex.increment : 1,
                                      sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
                .onChange(of: crown) { _, v in apply(v) }

                Button {
                    WKInterfaceDevice.current().play(.success)
                    model.complete(exercise: model.currentExercise, set: model.currentSet)
                    if model.isFinished { onAllDone() }
                } label: {
                    Image(systemName: "checkmark").font(.system(size: 20, weight: .black))
                        .foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
            }
            .onAppear { syncCrown() }
            .onChange(of: model.currentSet) { _, _ in syncCrown() }
            .onChange(of: model.currentExercise) { _, _ in syncCrown() }
            .onChange(of: field) { _, _ in syncCrown() }
            .sheet(isPresented: $showInfo) { ExerciseInfoWatch(exerciseId: ex.exerciseId, note: ex.suggestionNote) }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 36)).foregroundStyle(Theme.accent)
                Text("Alle Sätze erledigt").font(.app(15, .bold))
                Text("Finger nach rechts wischen zum Beenden").font(.app(12)).foregroundStyle(.secondary)
            }
        }
    }

    private func setLabel(_ ex: DraftExercise, _ set: DraftSet) -> String {
        let works = ex.sets.filter { $0.type == .normal }
        if set.type == .warmup { return "AUFWÄRMEN" }
        if set.type == .drop { return "DROPSATZ" }
        let idx = ex.sets.prefix(model.currentSet + 1).filter { $0.type == .normal }.count
        let ss = model.supersetGroup(of: model.currentExercise).count > 1 ? " · SUPERSATZ" : ""
        return "SATZ \(idx)/\(works.count)\(ss)"
    }

    /// Antippen wählt, was die Krone ändert (grün umrandet + Kronen-Symbol).
    private func valueBox(_ value: String, _ unit: String, _ f: EditField) -> some View {
        let active = field == f
        return VStack(spacing: 0) {
            Text(value).font(.app(30, .heavy, italic: true)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
            HStack(spacing: 3) {
                if active { Image(systemName: "arrow.up.arrow.down").font(.system(size: 8, weight: .bold)) }
                Text(unit).font(.app(10, .bold))
            }
            .foregroundStyle(active ? Theme.accent : .secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(active ? Theme.accent.opacity(0.14) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? Theme.accent : .clear, lineWidth: 2))
        .contentShape(Rectangle())
        .onTapGesture {
            field = f
            WKInterfaceDevice.current().play(.click)
        }
    }

    private func syncCrown() {
        guard let set = model.currentDraftSet else { return }
        crown = field == .weight ? set.weight : Double(set.reps)
    }

    private func apply(_ v: Double) {
        let e = model.currentExercise, s = model.currentSet
        guard model.exercises.indices.contains(e), model.exercises[e].sets.indices.contains(s) else { return }
        if field == .weight { model.exercises[e].sets[s].weight = max(0, v) }
        else { model.exercises[e].sets[s].reps = max(0, Int(v.rounded())) }
    }
}

// MARK: - Pause

struct RestPage: View {
    @ObservedObject var model: WorkoutSessionModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = max(0, (model.restEnd ?? ctx.date).timeIntervalSince(ctx.date))
            let progress = model.restTotal > 0 ? left / Double(model.restTotal) : 0
            VStack(spacing: 6) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.15), lineWidth: 7)
                    Circle().trim(from: 0, to: progress)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("PAUSE").font(.app(10, .bold)).foregroundStyle(.secondary)
                        Text(Fmt.duration(left)).font(.app(28, .heavy, italic: true)).monospacedDigit()
                    }
                }
                .frame(height: 96)
                if let ex = model.current, let set = model.currentDraftSet {
                    Text("Als Nächstes: \(ex.name)").font(.app(11)).lineLimit(1).foregroundStyle(.secondary)
                    Text("\(Fmt.weight(set.weight)) kg × \(set.reps)").font(.app(13, .bold))
                }
                HStack {
                    Button("+30") { model.addRest(30) }
                    Button("Weiter") { model.skipRest() }.tint(Theme.accent)
                }
                .font(.app(14, .bold))
            }
        }
    }
}

// MARK: - Werte (Puls, Zeit, Kalorien)

struct MetricsPage: View {
    @EnvironmentObject var workout: WorkoutManager
    @ObservedObject var model: WorkoutSessionModel
    var onEnd: () -> Void
    var onDiscard: () -> Void
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                    Text(Fmt.duration(ctx.date.timeIntervalSince(model.start)))
                        .font(.app(30, .heavy, italic: true)).monospacedDigit().foregroundStyle(Theme.accent)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(workout.heartRate > 0 ? "\(Int(workout.heartRate))" : "--").font(.app(26, .bold)).monospacedDigit()
                    Text("BPM").font(.app(12, .bold)).foregroundStyle(Theme.heart)
                }
                Text("\(Int(workout.activeEnergy)) kcal aktiv · \(model.doneSets)/\(model.totalSets) Sätze")
                    .font(.app(12)).foregroundStyle(.secondary)
                if let err = workout.errorText { Text(err).font(.app(11)).foregroundStyle(.orange) }
                HStack {
                    Button { workout.togglePause() } label: {
                        Image(systemName: workout.paused ? "play.fill" : "pause.fill")
                    }
                    Button { confirm = true } label: { Image(systemName: "xmark") }
                        .tint(Theme.danger)
                }
                .padding(.top, 4)
            }
        }
        .confirmationDialog("Training beenden?", isPresented: $confirm) {
            Button("Speichern", action: onEnd)
            Button("Verwerfen", role: .destructive, action: onDiscard)
            Button("Weiter trainieren", role: .cancel) {}
        }
    }
}

// MARK: - Übungsliste

struct ExerciseListPage: View {
    @ObservedObject var model: WorkoutSessionModel
    var onSelect: () -> Void

    var body: some View {
        List {
            ForEach(Array(model.exercises.enumerated()), id: \.element.id) { i, ex in
                Button {
                    model.jump(toExercise: i)
                    onSelect()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(ex.name).font(.app(14, .bold)).lineLimit(2)
                            Text("\(ex.sets.filter(\.done).count)/\(ex.sets.count) Sätze").font(.app(11)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if ex.sets.allSatisfy(\.done) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                        } else if i == model.currentExercise {
                            Image(systemName: "arrowtriangle.right.fill").foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            Button("+ Satz zur aktuellen Übung") { model.addSet(to: model.currentExercise); onSelect() }
                .font(.app(13))
        }
    }
}

struct ExerciseInfoWatch: View {
    @EnvironmentObject var store: WatchStore
    let exerciseId: String
    let note: String?

    var body: some View {
        let ex = ExerciseLibrary.exercise(exerciseId, custom: store.customExercises)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(ex?.name ?? exerciseId).font(.app(16, .bold))
                if ExerciseMedia.hasImages(exerciseId) {
                    ExerciseAnimationView(exerciseId: exerciseId, cornerRadius: 12)
                }
                if let note { Text(note).font(.app(13, .bold)).foregroundStyle(Theme.accent) }
                if let ex {
                    Text("Hauptmuskeln").font(.app(11)).foregroundStyle(.secondary)
                    Text(ex.primary.map(\.name).joined(separator: ", ")).font(.app(13))
                    if !ex.secondary.isEmpty {
                        Text("Unterstützend").font(.app(11)).foregroundStyle(.secondary)
                        Text(ex.secondary.map(\.name).joined(separator: ", ")).font(.app(13))
                    }
                    Text(ex.equipment.name).font(.app(12)).foregroundStyle(.secondary)
                }
            }
        }
    }
}
