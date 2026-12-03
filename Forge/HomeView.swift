import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    var selectTab: (Int) -> Void
    @State private var activePlan: WorkoutPlan?

    private var weekLogs: [WorkoutLog] {
        let start = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return store.logs.filter { $0.start >= start }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Fmt.dayFormatter.string(from: Date()).uppercased())
                        .font(.app(13, .bold)).tracking(1.2).foregroundStyle(.secondary)
                    HeadlineText(text: "Bereit zum Wachsen", size: 36)

                    if let days = AppExpiry.daysLeft, days <= 2 {
                        Card {
                            Label("App läuft in \(max(days, 0)) Tag\(days == 1 ? "" : "en") ab", systemImage: "exclamationmark.arrow.circlepath")
                                .font(.app(16, .bold))
                            Text("Mac öffnen, iPhone verbinden, in Xcode ▶︎ drücken. Deine Daten bleiben.")
                                .font(.app(14)).foregroundStyle(.secondary)
                        }
                    }

                    // Tagesverbrauch
                    Card {
                        SectionTitle(text: "Verbrauch heute")
                        BigNumber(value: Fmt.number(health.totalToday), unit: "kcal", size: 46)
                        HStack(spacing: 18) {
                            mini("Aktiv", health.activeToday)
                            mini("Grundumsatz", health.restingToday)
                        }
                        if !health.available {
                            Text("Apple Health ist auf diesem Gerät nicht verfügbar.").font(.app(13)).foregroundStyle(.secondary)
                        }
                    }

                    // Woche
                    HStack(spacing: 12) {
                        Card {
                            SectionTitle(text: "Trainings")
                            BigNumber(value: "\(weekLogs.count)", unit: "diese Woche", size: 34)
                        }
                        Card {
                            SectionTitle(text: "Sätze")
                            BigNumber(value: "\(weekLogs.reduce(0) { $0 + $1.workSetCount })", unit: "", size: 34)
                        }
                    }

                    SectionTitle(text: "Training starten", trailing: "Uhr oder Handy")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(store.plans) { plan in
                                Button { activePlan = plan } label: { planCard(plan) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    Text("Tipp: Auf der Uhr starten, dann kann das Handy in der Garderobe bleiben.")
                        .font(.app(13)).foregroundStyle(.secondary)

                    if let last = store.sortedLogs.first {
                        SectionTitle(text: "Letztes Training")
                        NavigationLink { WorkoutDetailView(log: last) } label: {
                            Card {
                                HStack {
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
                        SectionTitle(text: "Körpergewicht")
                        Button { selectTab(3) } label: {
                            Card { BigNumber(value: Fmt.weight(w), unit: "kg", label: "Zuletzt eingetragen", size: 34) }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
            .refreshable { health.refresh() }
            .onAppear { health.refresh() }
            .fullScreenCover(item: $activePlan) { plan in
                PhoneWorkoutView(plan: plan, custom: store.customExercises, lastSets: store.lastSets)
            }
        }
    }

    private func mini(_ label: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.app(12)).foregroundStyle(.secondary)
            Text("\(Fmt.number(value)) kcal").font(.app(15, .bold)).monospacedDigit()
        }
    }

    private func planCard(_ plan: WorkoutPlan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "play.fill")
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 34, height: 34)
                .background(Theme.accent, in: Circle())
            Spacer()
            Text(plan.name.uppercased()).font(.app(20, .heavy, italic: true)).lineLimit(1)
            Text("\(plan.exercises.count) Übungen").font(.app(13)).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 160, height: 150, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
