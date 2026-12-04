import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    var selectTab: (Int) -> Void
    @State private var activePlan: WorkoutPlan?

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
                        WeekStrip(days: store.weekDays)
                        HStack(spacing: 0) {
                            weekStat("\(store.weekLogs.count)/3", "Trainings")
                            weekStat("\(store.weekLogs.reduce(0) { $0 + $1.workSetCount })", "Sätze")
                            weekStat(Fmt.number(store.weekLogs.reduce(0) { $0 + $1.volume }), "kg bewegt")
                        }
                        .padding(.top, 4)
                    }

                    // Tagesverbrauch
                    Card {
                        SectionTitle(text: "Verbrauch heute")
                        HStack(spacing: 20) {
                            CalorieRing(active: health.activeToday, resting: health.restingToday)
                                .frame(width: 104, height: 104)
                            VStack(alignment: .leading, spacing: 10) {
                                BigNumber(value: Fmt.number(health.totalToday), unit: "kcal", size: 36)
                                HStack(spacing: 16) {
                                    legend(Theme.accent, "Aktiv", health.activeToday)
                                    legend(Color.primary.opacity(0.35), "Grundumsatz", health.restingToday)
                                }
                            }
                        }
                        if !health.available {
                            Text("Apple Health ist auf diesem Gerät nicht verfügbar.").font(.app(13)).foregroundStyle(.secondary)
                        }
                    }

                    // Muskeln diese Woche
                    Button { selectTab(2) } label: {
                        Card {
                            HStack {
                                SectionTitle(text: "Muskeln diese Woche")
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary).padding(.top, 8)
                            }
                            MuscleMapView(values: Progression.setsPerMuscle(store.weekLogs, custom: store.customExercises), maxValue: 12)
                                .frame(height: 190)
                            if store.weekLogs.isEmpty {
                                Text("Nach deinem ersten Training dieser Woche leuchten hier die trainierten Muskeln.")
                                    .font(.app(13)).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    SectionTitle(text: "Alle Pläne", trailing: "Uhr oder Handy")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(store.plans.enumerated()), id: \.element.id) { i, plan in
                                Button { activePlan = plan } label: { planCard(plan, index: i) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }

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
                        Button { selectTab(3) } label: {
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
            .refreshable { health.refresh() }
            .onAppear { health.refresh() }
            .fullScreenCover(item: $activePlan) { plan in
                PhoneWorkoutView(plan: plan, custom: store.customExercises, lastSets: store.lastSets)
            }
        }
    }

    // MARK: Bausteine

    private func nextWorkoutCard(_ plan: WorkoutPlan) -> some View {
        let i = store.planIndex(plan.id)
        let fg = PlanPalette.onColor(i)
        let sets = plan.exercises.reduce(0) { $0 + $1.sets }
        let muscles = Set(plan.exercises.compactMap { store.exercise($0.exerciseId)?.primary.first?.region })
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("NÄCHSTES TRAINING").font(.app(12, .bold)).tracking(1.4)
                Spacer()
                Image(systemName: "figure.strengthtraining.traditional").font(.system(size: 22, weight: .bold))
            }
            Text(plan.name.uppercased())
                .font(.app(34, .heavy, italic: true))
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("\(plan.exercises.count) Übungen · \(sets) Sätze · ca. \(estimatedMinutes(plan)) Min.")
                .font(.app(14, .bold)).opacity(0.75)
            Text(MuscleRegion.allCases.filter { muscles.contains($0) }.map(\.name).joined(separator: " · "))
                .font(.app(13)).opacity(0.75)
            Button { activePlan = plan } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Auf dem Handy starten")
                }
                .font(.app(16, .bold))
                .foregroundStyle(PlanPalette.color(i))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(fg, in: Capsule())
            }
            .buttonStyle(.plain)
            HStack(spacing: 6) {
                Image(systemName: "applewatch")
                Text("Oder auf der Uhr: FORGE → \(plan.name)")
            }
            .font(.app(12, .bold)).opacity(0.75)
        }
        .foregroundStyle(fg)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PlanPalette.color(i), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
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
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .top) {
            Rectangle().fill(PlanPalette.color(index)).frame(height: 4)
                .clipShape(RoundedRectangle(cornerRadius: 2))
                .padding(.horizontal, 20)
        }
    }
}
