import SwiftUI

/// Trainingstage wählen und ans Training erinnern lassen.
struct TrainingDaysCard: View {
    @EnvironmentObject var store: AppStore

    private let order = [2, 3, 4, 5, 6, 7, 1]
    private let names = ["", "So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(text: "Deine Trainingstage")
                Spacer()
                Text("\(store.settings.trainingDays.count)× pro Woche").font(.app(13, .bold)).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(order, id: \.self) { d in
                    let on = store.settings.trainingDays.contains(d)
                    Button {
                        if on { store.settings.trainingDays.removeAll { $0 == d } } else { store.settings.trainingDays.append(d) }
                    } label: {
                        Text(names[d])
                            .font(.app(13, .bold))
                            .foregroundStyle(on ? Theme.onAccent : .primary)
                            .frame(maxWidth: .infinity).frame(height: 38)
                            .background(on ? Theme.accent : Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
            Toggle(isOn: $store.settings.trainingReminder) {
                Label("Erinnern um \(store.settings.trainingHour):00", systemImage: "bell.fill").font(.app(15))
            }
            .tint(Theme.accent)
            if store.settings.trainingReminder {
                Stepper("Uhrzeit: \(store.settings.trainingHour):00", value: $store.settings.trainingHour, in: 5...22)
                    .font(.app(15))
            }
            Text(hint).font(.app(12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .cardStyle()
    }

    /// Ehrlicher Hinweis zur Verteilung: Ganzkörper braucht ca. 48 h Pause pro Muskel.
    private var hint: String {
        let days = store.settings.trainingDays
        let pos = order.enumerated().filter { days.contains($0.element) }.map(\.offset)
        var back2back = false
        for i in pos.indices {
            let next = pos[(i + 1) % pos.count]
            if pos.count > 1 && (next - pos[i] + 7) % 7 == 1 { back2back = true }
        }
        if days.isEmpty { return "Wähle die Tage, an denen du ins Gym gehst." }
        if back2back { return "Zwei Tage direkt hintereinander: Bei Ganzkörper braucht ein Muskel etwa 2 Tage Erholung. Besser ein Tag Pause dazwischen." }
        return "Gut verteilt. Bei Ganzkörper ist ein Tag Pause zwischen den Trainings ideal. Hast du heute schon trainiert, kommt keine Erinnerung."
    }
}
