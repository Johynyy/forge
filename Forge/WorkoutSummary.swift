import SwiftUI

/// Nach dem Training: was du geschafft hast und was beim nächsten Mal anders ist.
struct WorkoutSummaryView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    let log: WorkoutLog
    let onDone: () -> Void
    @State private var feeling: String?
    @State private var shown = false

    private var current: WorkoutLog {
        var l = log
        l.feeling = feeling
        return l
    }

    var body: some View {
        let increases = store.increases(after: current)
        let records = store.records(since: log.start).filter { $0.date == log.start }
        VStack(spacing: 0) {
            Page {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "checkmark").font(.system(size: 30, weight: .black)).foregroundStyle(Theme.onAccent)
                        .frame(width: 68, height: 68).background(Theme.accent, in: Circle())
                        .scaleEffect(shown ? 1 : 0.4).opacity(shown ? 1 : 0)
                    Text("\(log.planName) geschafft").font(.display(38)).accessibilityAddTraits(.isHeader)
                    Text(store.nextPlan.map { "Als Nächstes kommt \($0.name)." } ?? "").font(.app(17)).foregroundStyle(Theme.secondary)
                }
                .padding(.top, 28).padding(.bottom, 8)

                Card {
                    HStack {
                        Stat(value: Fmt.duration(log.duration), label: "Dauer")
                        Stat(value: "\(log.workSetCount)", label: "Sätze")
                        Stat(value: Fmt.number(log.volume), unit: "kg", label: "bewegt")
                    }
                }

                Card {
                    CardTitle(text: "Wie war es?")
                    ChoiceRow(options: [("leicht", "Zu leicht"), ("passt", "Genau richtig"), ("schwer", "Zu schwer")],
                              selection: feeling, height: 52) { value in
                        feeling = value
                        store.setFeeling(value, for: log.id)
                    }
                    Text(feelingText).font(.app(14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                }

                if !increases.isEmpty {
                    Card {
                        CardTitle(text: "Nächstes Mal mehr Gewicht", trailing: "\(increases.count)")
                        ForEach(increases) { up in
                            HStack {
                                Text(store.exerciseName(up.exerciseId)).font(.app(15)).lineLimit(2)
                                Spacer()
                                Text("\(Fmt.weight(up.from)) → \(Fmt.weight(up.to)) kg").font(.app(15, .semibold)).monospacedDigit()
                                    .foregroundStyle(Theme.accentText)
                            }
                        }
                    }
                }

                if !records.isEmpty {
                    Card {
                        CardTitle(text: "Neue Bestwerte", trailing: "\(records.count)")
                        ForEach(records) { r in
                            HStack {
                                Text(store.exerciseName(r.exerciseId)).font(.app(15)).lineLimit(2)
                                Spacer()
                                Text(Fmt.set(r.set.weight, r.set.reps)).font(.app(15, .semibold)).monospacedDigit()
                            }
                        }
                    }
                }

                heart
            }
            Button("Fertig", action: onDone).buttonStyle(PrimaryButtonStyle(height: 60))
                .padding(.horizontal, Space.page).padding(.vertical, 8)
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear { withAnimation(.spring(duration: 0.45, bounce: 0.35)) { shown = true } }
    }

    /// Puls aus Apple Health. Ohne Training-App auf der Uhr misst sie nur alle paar Minuten.
    @ViewBuilder private var heart: some View {
        if let avg = log.avgHeartRate {
            Card {
                CardTitle(text: "Puls")
                HStack {
                    Stat(value: "\(Int(avg))", label: "Durchschnitt")
                    Stat(value: log.maxHeartRate.map { "\(Int($0))" } ?? "–", label: "Höchster")
                    Stat(value: log.activeEnergy.map { Fmt.number($0) } ?? "–", unit: "kcal", label: "aktiv")
                }
                Text(heartText(avg)).font(.app(14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
        } else if health.available && !DemoData.isEnabled {
            Notice(icon: "heart", title: "Puls wird aus Apple Health geladen",
                   text: "Tipp: Starte auf der Uhr „Traditionelles Krafttraining“, dann misst sie deinen Puls laufend.")
        }
    }

    private func heartText(_ avg: Double) -> String {
        guard let year = store.settings.birthYear else {
            return "Trag im Profil dein Geburtsjahr ein, dann siehst du, wie intensiv das Training war."
        }
        let maxHR = Double(220 - (Calendar.current.component(.year, from: Date()) - year))
        let pct = Int((avg / maxHR * 100).rounded())
        let level: String
        switch pct {
        case ..<55: level = "eher locker, normal fürs Krafttraining"
        case 55..<70: level = "mittel, typisch fürs Krafttraining mit Pausen"
        default: level = "hoch, du hast Gas gegeben"
        }
        return "\(pct) % deines geschätzten Maximalpulses (220 minus Alter): \(level). Eine Schätzung, kein medizinischer Wert."
    }

    private var feelingText: String {
        switch feeling {
        case "leicht": return "Dann steigert FORGE schneller: Es reicht, wenn alle Sätze im Wiederholungsbereich waren."
        case "schwer": return "Verstanden. Mehr Gewicht gibt es nur, wenn du in allen Sätzen die obere Zahl geschafft hast."
        case "passt": return "Gut, es geht weiter wie geplant."
        default: return "Mit deiner Antwort plant FORGE die Gewichte fürs nächste Mal."
        }
    }
}
