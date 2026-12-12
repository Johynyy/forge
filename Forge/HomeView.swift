import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    var selectTab: (Int) -> Void
    @State private var activePlan: WorkoutPlan?
    @State private var showReport = false

    /// Wochenbericht-Karte am Sonntag und Montag.
    private var showReportCard: Bool {
        let wd = Calendar.current.component(.weekday, from: Date())
        return wd == 1 || wd == 2
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Fmt.dayFormatter.string(from: Date()).uppercased())
                            .font(.app(13, .bold)).tracking(1.2).foregroundStyle(.secondary)
                        HeadlineText(text: "Bereit zum Wachsen", size: 36)
                    }

                    if let days = AppExpiry.daysLeft, days <= 2 {
                        Card {
                            Label("App läuft in \(max(days, 0)) Tag\(days == 1 ? "" : "en") ab", systemImage: "exclamationmark.arrow.circlepath")
                                .font(.app(16, .bold))
                            Text("Mac öffnen, iPhone verbinden, in Xcode ▶︎ drücken. Deine Daten bleiben.")
                                .font(.app(14)).foregroundStyle(.secondary)
                        }
                    }

                    if store.isDeloadActive {
                        Card {
                            Label("Lockere Woche läuft", systemImage: "leaf.fill").font(.app(17, .bold))
                            Text("Bis \(Fmt.dayFormatter.string(from: store.settings.deloadUntil ?? Date())): −10 % Gewicht und etwa halb so viele Sätze. Deine Steigerung wird dadurch nicht zurückgesetzt.")
                                .font(.app(13)).foregroundStyle(.secondary)
                            Button("Lockere Woche beenden") { store.endDeload() }
                                .font(.app(14, .bold))
                        }
                    } else if store.shouldSuggestDeload {
                        Card {
                            Label("Zeit für eine lockere Woche?", systemImage: "leaf.fill").font(.app(17, .bold))
                            Text("Du trainierst seit \(store.weeksSinceDeload) Wochen am Stück. Eine Woche mit weniger Gewicht und Sätzen gibt Gelenken und Körper Erholung. Danach bist du meistens stärker als vorher.")
                                .font(.app(13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 10) {
                                Button { store.startDeload() } label: { Text("Starten") }
                                    .buttonStyle(AccentButtonStyle())
                                Button { store.snoozeDeload() } label: { Text("Später") }
                                    .buttonStyle(OutlineButtonStyle())
                            }
                        }
                    }

                    if showReportCard {
                        Button { showReport = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "chart.bar.doc.horizontal.fill")
                                    .font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.onAccent)
                                    .frame(width: 46, height: 46)
                                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Dein Wochenbericht ist da").font(.app(17, .bold))
                                    Text("Trainings, Kraft, Gewicht und Ernährung der Woche").font(.app(13)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                            .padding(16).cardStyle()
                        }
                        .buttonStyle(.plain)
                    }

                    if let next = store.nextPlan {
                        nextWorkoutCard(next)
                    }

                    // Woche
                    Card {
                        HStack {
                            SectionTitle(text: "Diese Woche")
                            Spacer()
                            if store.streakWeeks > 0 {
                                Label("\(store.streakWeeks) Woche\(store.streakWeeks == 1 ? "" : "n") am Stück", systemImage: "flame.fill")
                                    .font(.app(13, .bold))
                                    .padding(.top, 8)
                            }
                        }
                        WeekStrip(days: store.weekDays, plannedWeekdays: store.settings.trainingDays)
                        HStack(spacing: 0) {
                            weekStat("\(store.weekLogs.count)/3", "Trainings")
                            weekStat("\(store.weekLogs.reduce(0) { $0 + $1.workSetCount })", "Sätze")
                            weekStat(Fmt.number(store.weekLogs.reduce(0) { $0 + $1.volume }), "kg bewegt")
                        }
                        .padding(.top, 4)
                    }

                    // Energie heute: gegessen vs. verbraucht
                    Button { selectTab(2) } label: { energyCard }
                        .buttonStyle(.plain)

                    // Muskeln diese Woche
                    Button { selectTab(3) } label: {
                        Card {
                            HStack {
                                SectionTitle(text: "Muskeln diese Woche")
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary).padding(.top, 8)
                            }
                            MuscleMapView(values: Progression.setsPerMuscle(store.weekLogs, custom: store.customExercises), maxValue: 12)
                                .frame(height: 260)
                            if store.weekLogs.isEmpty {
                                Text("Nach deinem ersten Training dieser Woche leuchten hier die trainierten Muskeln.")
                                    .font(.app(13)).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    if let last = store.sortedLogs.first {
                        SectionTitle(text: "Letztes Training")
                        NavigationLink { WorkoutDetailView(log: last) } label: {
                            Card {
                                HStack(spacing: 12) {
                                    ColorBar(color: PlanPalette.color(store.planIndex(last.planId))).frame(height: 40)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(last.planName).font(.app(18, .bold))
                                        Text("\(Fmt.dayFormatter.string(from: last.start)) · \(Fmt.duration(last.duration)) · \(last.workSetCount) Sätze")
                                            .font(.app(14)).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    if let w = store.latestWeight {
                        Button { selectTab(4) } label: {
                            Card {
                                SectionTitle(text: "Körpergewicht")
                                BigNumber(value: Fmt.weight(w), unit: "kg", label: "Zuletzt eingetragen", size: 30)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .refreshable { health.refresh() }
            .onAppear {
                health.refresh()
                // Nur für automatische Screenshots im Simulator.
                if DemoData.isEnabled && UserDefaults.standard.bool(forKey: "demoWorkout") && activePlan == nil {
                    activePlan = store.nextPlan
                }
                if DemoData.isEnabled && UserDefaults.standard.bool(forKey: "demoReport") { showReport = true }
            }
            .sheet(isPresented: $showReport) { WeeklyReportView() }
            .fullScreenCover(item: $activePlan) { plan in
                PhoneWorkoutView(plan: plan, custom: store.customExercises, lastSets: store.lastSets, feelings: store.lastFeelings,
                                 plateaus: store.plateauExercises, deload: store.isDeloadActive)
            }
        }
    }

    // MARK: Bausteine

    private func nextWorkoutCard(_ plan: WorkoutPlan) -> some View {
        let i = store.planIndex(plan.id)
        let color = PlanPalette.color(i)
        let sets = plan.exercises.reduce(0) { $0 + $1.sets }
        let muscles = Set(plan.exercises.compactMap { store.exercise($0.exerciseId)?.primary.first?.region })
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("NÄCHSTES TRAINING").font(.app(12, .bold)).tracking(1.4).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(PlanPalette.onColor(i))
                    .frame(width: 40, height: 40)
                    .background(color, in: Circle())
            }
            Text(plan.name.uppercased())
                .font(.app(36, .heavy, italic: true))
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 8) {
                infoPill("\(plan.exercises.count) Übungen")
                infoPill("\(sets) Sätze")
                infoPill("~\(estimatedMinutes(plan)) Min.")
            }
            Text(MuscleRegion.allCases.filter { muscles.contains($0) }.map(\.name).joined(separator: " · "))
                .font(.app(13)).foregroundStyle(.secondary)
            Button { activePlan = plan } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Training starten")
                }
                .font(.app(17, .bold))
                .foregroundStyle(PlanPalette.onColor(i))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(LinearGradient(colors: [color, color.opacity(0.82)], startPoint: .leading, endPoint: .trailing)))
                .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 1))
                .shadow(color: color.opacity(0.5), radius: 16, y: 6)
            }
            .buttonStyle(.plain)
            HStack(spacing: 6) {
                Image(systemName: "applewatch")
                Text("Ohne Handy: auf der Uhr FORGE → \(plan.name)")
            }
            .font(.app(12, .bold)).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            ZStack(alignment: .bottomTrailing) {
                GlowBackground(color: color)
                Text(planLetter(plan.name))
                    .font(.app(190, .heavy, italic: true))
                    .foregroundStyle(color.opacity(0.13))
                    .offset(x: 10, y: 40)
                    .clipped()
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
    }

    /// „Tag A – Montag“ → „A“
    private func planLetter(_ name: String) -> String {
        let words = name.split(separator: " ").map(String.init).filter { $0.first?.isLetter == true }
        return (words.last(where: { $0.count <= 2 }) ?? String(name.prefix(1))).uppercased()
    }

    private func infoPill(_ text: String) -> some View {
        Text(text).font(.app(13, .bold))
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.10), lineWidth: 1))
    }

    private var energyCard: some View {
        let goals = store.nutritionGoals(healthAverage: health.dailyAverage7)
        let eaten = store.eaten(on: Date())
        let balance = eaten.kcal - health.totalToday
        return Card {
            HStack {
                SectionTitle(text: "Energie heute")
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary).padding(.top, 8)
            }
            HStack(spacing: 18) {
                ZStack {
                    GoalRing(value: eaten.kcal, goal: goals.kcal, color: Theme.accent, lineWidth: 12)
                        .frame(width: 104, height: 104)
                    CalorieRing(active: health.activeToday, resting: health.restingToday, lineWidth: 8)
                        .frame(width: 64, height: 64)
                }
                VStack(alignment: .leading, spacing: 8) {
                    energyRow(Theme.accent, "Gegessen", "\(Fmt.number(eaten.kcal)) / \(Fmt.number(goals.kcal))")
                    energyRow(Color.primary.opacity(0.5), "Verbraucht", Fmt.number(health.totalToday))
                    energyRow(balance >= 0 ? Theme.accent : Theme.danger, "Bilanz", "\(balance >= 0 ? "+" : "−")\(Fmt.number(abs(balance)))")
                }
            }
            if !health.available {
                Text("Apple Health ist auf diesem Gerät nicht verfügbar.").font(.app(13)).foregroundStyle(.secondary)
            }
        }
    }

    private func energyRow(_ color: Color, _ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.app(12)).foregroundStyle(.secondary)
                Text("\(value) kcal").font(.app(16, .bold)).monospacedDigit()
            }
        }
    }

    private func estimatedMinutes(_ plan: WorkoutPlan) -> Int {
        let seconds = plan.exercises.reduce(0) { total, pe in
            total + (pe.sets + pe.warmupSets) * (pe.restSeconds + 45)
        }
        return max(10, Int((Double(seconds) / 60 / 5).rounded()) * 5)
    }

    private func weekStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.app(20, .heavy, italic: true)).monospacedDigit()
            Text(label).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func legend(_ color: Color, _ label: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.app(12)).foregroundStyle(.secondary)
            }
            Text("\(Fmt.number(value)) kcal").font(.app(15, .bold)).monospacedDigit()
        }
    }

    private func planCard(_ plan: WorkoutPlan, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "play.fill")
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(PlanPalette.onColor(index))
                .frame(width: 34, height: 34)
                .background(PlanPalette.color(index), in: Circle())
            Spacer()
            Text(plan.name.uppercased())
                .font(.app(18, .heavy, italic: true))
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(plan.exercises.count) Übungen").font(.app(13)).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 170, height: 156, alignment: .leading)
        .cardStyle()
        .overlay(alignment: .top) {
            Rectangle().fill(PlanPalette.color(index)).frame(height: 4)
                .clipShape(RoundedRectangle(cornerRadius: 2))
                .padding(.horizontal, 20)
        }
    }
}
