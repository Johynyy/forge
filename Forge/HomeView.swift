import SwiftUI

/// Startseite: oben das nächste Training mit dem Startknopf, darunter Woche, Energie und Muskeln.
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    @EnvironmentObject private var nav: Navigator
    @State private var showReport = false

    /// Den Wochenbericht gibt es am Sonntag und Montag auf der Startseite (sonst unter Fortschritt).
    private var showReportCard: Bool {
        let weekday = Calendar.current.component(.weekday, from: Date())
        return weekday == 1 || weekday == 2
    }

    var body: some View {
        NavigationStack {
            Page(title: "Heute", subtitle: Fmt.longDayFormatter.string(from: Date())) {
                notices
                if let plan = store.nextPlan { NextWorkoutCard(plan: plan) }
                deload
                weekCard
                if showReportCard {
                    Button { showReport = true } label: {
                        Card { CardTitle(text: "Dein Wochenbericht ist da", chevron: true) }
                    }
                    .buttonStyle(RowButtonStyle())
                }
                Button { nav.tab = .food } label: { energyCard }.buttonStyle(RowButtonStyle())
                Button { nav.tab = .progress } label: { muscleCard }.buttonStyle(RowButtonStyle())
                lastWorkout
                weightCard
            }
            .refreshable { health.refresh() }
            .tabRoot()
            .onAppear {
                health.refresh()
                if DemoData.wants("demoReport") { showReport = true }
            }
            .sheet(isPresented: $showReport) { WeeklyReportView() }
        }
    }

    // MARK: Hinweise

    @ViewBuilder private var notices: some View {
        if let open = store.activeWorkout { UnfinishedWorkoutCard(snapshot: open) }
        if store.saveFailed {
            Notice(icon: "exclamationmark.triangle.fill", title: "Speichern hat nicht geklappt",
                   text: "Wahrscheinlich ist der iPhone-Speicher voll. Lösche etwas, dann versucht es FORGE bei der nächsten Änderung wieder.",
                   tint: Theme.warning)
        }
        if let days = AppExpiry.daysLeft, days <= 2 {
            Notice(icon: "clock.arrow.circlepath",
                   title: days <= 0 ? "App läuft heute ab" : "App läuft in \(days) Tag\(days == 1 ? "" : "en") ab",
                   text: "iPhone mit dem Mac verbinden und in Xcode auf ▶ drücken. Deine Daten bleiben.", tint: Theme.warning)
        }
    }

    @ViewBuilder private var deload: some View {
        if store.isDeloadActive {
            Notice(icon: "leaf.fill", title: "Lockere Woche bis \(Fmt.dayFormatter.string(from: store.settings.deloadUntil ?? Date()))",
                   text: "10 % weniger Gewicht und etwa halb so viele Sätze. Deine Steigerung geht danach normal weiter.") {
                Button("Lockere Woche beenden") { store.endDeload() }.buttonStyle(SecondaryButtonStyle())
            }
        } else if store.shouldSuggestDeload {
            Notice(icon: "leaf.fill", title: "Zeit für eine lockere Woche?",
                   text: "Du trainierst seit \(store.weeksSinceDeload) Wochen am Stück. Eine Woche mit weniger Gewicht gibt den Gelenken Erholung. Danach bist du meistens stärker.") {
                HStack(spacing: 8) {
                    Button("Später") { store.snoozeDeload() }
                    Button("Starten") { store.startDeload() }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    // MARK: Karten

    private var weekCard: some View {
        let week = store.weekLogs
        return Card(spacing: 14) {
            CardTitle(text: "Diese Woche", trailing: store.streakWeeks > 1 ? "\(store.streakWeeks) Wochen am Stück" : nil)
            WeekStrip(days: store.weekDays)
            HStack {
                Stat(value: "\(week.count)/\(store.weeklyGoal)", label: "Trainings")
                Stat(value: "\(week.reduce(0) { $0 + $1.workSetCount })", label: "Sätze")
                Stat(value: Fmt.number(week.reduce(0) { $0 + $1.volume }), unit: "kg", label: "bewegt")
            }
        }
    }

    private var energyCard: some View {
        let goals = store.nutritionGoals(healthAverage: health.dailyAverage7)
        let eaten = store.eaten(on: Date())
        return Card {
            CardTitle(text: "Energie", chevron: true)
            HStack(spacing: 18) {
                GoalRing(value: eaten.kcal, goal: goals.kcal, lineWidth: 11) {
                    Text("\(Int((goals.kcal > 0 ? eaten.kcal / goals.kcal : 0) * 100)) %").font(.display(20))
                }
                .frame(width: 92, height: 92)
                VStack(spacing: 8) {
                    ValueRow(label: "Gegessen", value: "\(Fmt.number(eaten.kcal)) kcal")
                    ValueRow(label: "Ziel", value: "\(Fmt.number(goals.kcal)) kcal")
                    ValueRow(label: "Verbraucht", value: health.available ? "\(Fmt.number(health.totalToday)) kcal" : "–")
                }
            }
        }
    }

    private var muscleCard: some View {
        Card {
            CardTitle(text: "Muskeln diese Woche", chevron: true)
            MuscleMapView(values: Progression.setsPerMuscle(store.weekLogs, custom: store.customExercises), maxValue: 12)
                .frame(height: 260)
            if store.weekLogs.isEmpty {
                Text("Nach dem ersten Training der Woche siehst du hier, was du trainiert hast.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
        }
    }

    @ViewBuilder private var lastWorkout: some View {
        if let last = store.sortedLogs.first {
            NavigationLink { WorkoutDetailView(log: last) } label: {
                Card {
                    CardTitle(text: "Letztes Training", chevron: true)
                    WorkoutRow(log: last)
                }
            }
            .buttonStyle(RowButtonStyle())
        }
    }

    @ViewBuilder private var weightCard: some View {
        if let w = store.latestWeight {
            Button { nav.tab = .profile } label: {
                Card {
                    CardTitle(text: "Körpergewicht", trailing: store.weeklyWeightChange.map { "\(Fmt.signed($0)) kg pro Woche" }, chevron: true)
                    Stat(value: Fmt.weight(w), unit: "kg", label: "zuletzt eingetragen", size: 32)
                }
            }
            .buttonStyle(RowButtonStyle())
        }
    }
}

// MARK: - Nächstes Training

struct NextWorkoutCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var nav: Navigator
    let plan: WorkoutPlan

    private var regions: String {
        let trained = Set(plan.exercises.compactMap { store.exercise($0.exerciseId)?.mainRegion })
        return MuscleRegion.allCases.filter { trained.contains($0) }.map(\.name).joined(separator: ", ")
    }

    var body: some View {
        Card(padding: 18, spacing: 16) {
            NavigationLink { PlanDetailView(planId: plan.id) } label: {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 14) {
                        PlanBadge(letter: plan.letter, size: 72, filled: true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.nextTrainingLabel).font(.app(15, .semibold)).foregroundStyle(Theme.accentText)
                            ViewThatFits(in: .horizontal) {
                                Text(plan.name).font(.display(32)).lineLimit(1)
                                Text(plan.name).font(.display(22)).lineLimit(2).multilineTextAlignment(.leading)
                            }
                            Text(regions).font(.app(14)).foregroundStyle(Theme.secondary).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Chevron().padding(.top, 6)
                    }
                    HStack(spacing: 6) {
                        ForEach(plan.exercises.prefix(7)) { pe in
                            Color.clear.aspectRatio(1, contentMode: .fit)
                                .overlay { GeometryReader { ExerciseThumb(exerciseId: pe.exerciseId, size: $0.size.width) } }
                        }
                    }
                    Text("\(plan.exercises.count) Übungen · \(plan.setCount) Sätze · ca. \(plan.estimatedMinutes) Min.")
                        .font(.app(15)).foregroundStyle(Theme.secondary)
                }
            }
            .buttonStyle(RowButtonStyle())
            Button { nav.start(plan, store: store) } label: { Label("Training starten", systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(height: 60))
        }
    }
}

/// Training, das nicht beendet wurde (App geschlossen, Akku leer oder absichtlich pausiert).
struct UnfinishedWorkoutCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var nav: Navigator
    let snapshot: WorkoutSessionModel.Snapshot
    @State private var confirmDiscard = false

    private var started: String {
        let time = snapshot.start.formatted(.dateTime.hour().minute().locale(Fmt.locale))
        return Calendar.current.isDateInToday(snapshot.start) ? "heute um \(time)" : Fmt.dayFormatter.string(from: snapshot.start)
    }

    var body: some View {
        Notice(icon: "pause.circle.fill", title: "\(snapshot.planName) ist noch offen",
               text: "\(snapshot.doneSets) von \(snapshot.totalSets) Sätzen, gestartet \(started).") {
            Button { nav.resume(store: store) } label: { Label("Weitermachen", systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(height: 52))
            HStack(spacing: 8) {
                if snapshot.doneSets > 0 { Button("So speichern") { withAnimation { _ = store.saveUnfinishedWorkout() } } }
                Button("Verwerfen") { confirmDiscard = true }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .confirmationDialog("Angefangenes Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { withAnimation { store.keepActiveWorkout(nil) } }
        }
    }
}

/// Ein gespeichertes Training als Zeile.
struct WorkoutRow: View {
    let log: WorkoutLog

    var body: some View {
        HStack(spacing: 12) {
            PlanBadge(letter: log.letter, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(log.planName).font(.app(16, .semibold)).lineLimit(1)
                Text("\(Fmt.dayFormatter.string(from: log.start)) · \(Fmt.minutes(log.duration)) · \(log.workSetCount) Sätze")
                    .font(.app(14)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
