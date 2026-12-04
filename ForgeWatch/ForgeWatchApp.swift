import SwiftUI

@main
struct ForgeWatchApp: App {
    @StateObject private var store = WatchStore()
    @StateObject private var workout = WorkoutManager()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(store)
                .environmentObject(workout)
                .tint(Theme.accent)
                .onAppear { workout.requestAuthorization() }
        }
    }
}

struct WatchRootView: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var workout: WorkoutManager
    @State private var session: WorkoutSessionModel?
    @State private var summary: WorkoutLog?

    var body: some View {
        if let session {
            WorkoutContainerView(model: session) { log in
                summary = log
                self.session = nil
            }
        } else if let summary {
            SummaryView(log: summary) { self.summary = nil }
        } else {
            NavigationStack {
                List {
                    if store.plans.isEmpty {
                        Text("Öffne FORGE einmal auf dem iPhone, dann erscheinen hier deine Pläne.")
                            .font(.app(14))
                    }
                    ForEach(Array(store.plans.enumerated()), id: \.element.id) { i, plan in
                        NavigationLink {
                            PlanPreviewView(plan: plan, colorIndex: i) { start(plan) }
                        } label: {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 2).fill(PlanPalette.color(i)).frame(width: 4)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(plan.name.uppercased()).font(.app(17, .heavy, italic: true))
                                        .lineLimit(2).minimumScaleFactor(0.7)
                                    Text("\(plan.exercises.count) Übungen").font(.app(13)).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .navigationTitle("FORGE")
                .onAppear { store.requestUpdate() }
            }
        }
    }

    private func start(_ plan: WorkoutPlan) {
        session = WorkoutSessionModel(plan: plan, custom: store.customExercises, lastSets: store.lastSets)
        workout.start()
    }
}

struct PlanPreviewView: View {
    @EnvironmentObject var store: WatchStore
    let plan: WorkoutPlan
    var colorIndex: Int = 0
    var onStart: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill").font(.app(17, .bold))
                        .foregroundStyle(PlanPalette.onColor(colorIndex))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(PlanPalette.color(colorIndex))

                ForEach(Array(plan.exercises.enumerated()), id: \.element.id) { i, pe in
                    let ex = ExerciseLibrary.exercise(pe.exerciseId, custom: store.customExercises)
                    let s = Progression.suggest(planExercise: pe, exercise: ex, lastSets: store.lastSets[pe.exerciseId])
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(i + 1). \(ex?.name ?? pe.exerciseId)").font(.app(14, .bold))
                        Text("\(pe.sets) × \(pe.repMin)–\(pe.repMax)\(s.map { " · \(Fmt.weight($0.weight)) kg" } ?? "")")
                            .font(.app(12)).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle(plan.name)
    }
}

struct SummaryView: View {
    let log: WorkoutLog
    var onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("STARK!").font(.app(26, .heavy, italic: true)).foregroundStyle(Theme.accent)
                row("Dauer", Fmt.duration(log.duration))
                row("Sätze", "\(log.workSetCount)")
                row("Bewegt", "\(Fmt.number(log.volume)) kg")
                if let hr = log.avgHeartRate, hr > 0 { row("Ø Puls", "\(Int(hr)) bpm") }
                if let kcal = log.activeEnergy, kcal > 0 { row("Aktiv", "\(Int(kcal)) kcal") }
                Text("Wird ans iPhone gesendet, sobald es in der Nähe ist.")
                    .font(.app(11)).foregroundStyle(.secondary)
                Button("Fertig", action: onDone)
                    .buttonStyle(.borderedProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
            }
        }
    }

    private func row(_ l: String, _ v: String) -> some View {
        HStack { Text(l).foregroundStyle(.secondary); Spacer(); Text(v).bold() }.font(.app(15))
    }
}
