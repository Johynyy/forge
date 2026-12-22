import SwiftUI

/// Trainingstage wählen und ans Training erinnern lassen.
struct TrainingDaysCard: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Card {
            CardTitle(text: "Trainingstage", trailing: "\(store.settings.trainingDays.count) pro Woche")
            HStack(spacing: 6) {
                ForEach(Fmt.weekOrder, id: \.self) { d in
                    let on = store.settings.trainingDays.contains(d)
                    Button { toggle(d) } label: {
                        Text(Fmt.weekdayShort[d]).font(.app(15, .semibold))
                            .foregroundStyle(on ? Theme.onAccent : .primary)
                            .frame(maxWidth: .infinity).frame(height: 46)
                            .background(on ? Theme.accent : Theme.control, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(RowButtonStyle())
                    .accessibilityLabel(Fmt.weekdayLong[d])
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .sensoryFeedback(.selection, trigger: store.settings.trainingDays)
            Text(hint).font(.app(14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Theme.line)
            Toggle("Ans Training erinnern", isOn: $store.settings.trainingReminder).font(.app(16))
            if store.settings.trainingReminder {
                Stepper("Um \(store.settings.trainingHour):00 Uhr", value: $store.settings.trainingHour, in: 5...22).font(.app(16))
            }
        }
    }

    private func toggle(_ d: Int) {
        if store.settings.trainingDays.contains(d) {
            store.settings.trainingDays.removeAll { $0 == d }
        } else {
            store.settings.trainingDays.append(d)
        }
    }

    /// Ganzkörper braucht pro Muskel etwa 48 Stunden Erholung.
    private var hint: String {
        let on = Fmt.weekOrder.map { store.settings.trainingDays.contains($0) }
        if !on.contains(true) { return "Wähle die Tage, an denen du ins Gym gehst." }
        let backToBack = on.indices.contains { on[$0] && on[($0 + 1) % 7] }
        return backToBack
            ? "Zwei Tage direkt hintereinander: Ein Muskel braucht etwa 2 Tage Erholung. Besser ist ein Tag Pause dazwischen."
            : "Verpasst du einen Tag, geht es beim nächsten Mal mit dem nächsten Buchstaben weiter."
    }
}
