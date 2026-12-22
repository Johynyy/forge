import SwiftUI

/// Drei kurze Fragen vor dem Training. Bei schlechter Tagesform schlägt FORGE einen leichteren Tag vor.
/// Alles ist vorausgewählt: Wenn es passt, reicht ein Tippen auf „Los geht’s“.
struct CheckInView: View {
    @EnvironmentObject private var health: HealthManager
    let planName: String
    let onStart: (_ easyDay: Bool, _ readiness: String) -> Void
    let onCancel: () -> Void

    @State private var soreness = 0   // 0 keiner, 1 leicht, 2 stark
    @State private var sleep = 0      // 0 gut, 1 okay, 2 schlecht
    @State private var energy = 0     // 0 top, 1 normal, 2 müde
    @State private var acceptEasy = true
    @State private var sleepText: String?
    @State private var recoveryText: String?
    @State private var loaded = false

    private var score: Int { soreness + sleep + energy }
    private var suggestEasy: Bool { score >= 4 || (soreness == 2 && score >= 3) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                IconButton(icon: "xmark", label: "Abbrechen", action: onCancel)
                Spacer()
            }
            .padding(.horizontal, Space.page).padding(.top, 6)
            Page(title: "Wie geht es dir heute?", subtitle: planName) {
                question("Muskelkater", ["Keiner", "Leicht", "Stark"], $soreness)
                question("Schlaf", ["Gut", "Okay", "Schlecht"], $sleep, hint: sleepText)
                question("Energie", ["Top", "Normal", "Müde"], $energy, hint: recoveryText)
            }
            VStack(spacing: 12) {
                verdict
                Button {
                    let easy = suggestEasy && acceptEasy
                    onStart(easy, easy ? "leicht" : (score == 0 ? "top" : "normal"))
                } label: { Label("Los geht’s", systemImage: "play.fill") }
                .buttonStyle(PrimaryButtonStyle(height: 60))
            }
            .padding(.horizontal, Space.page).padding(.vertical, 8)
        }
        .animation(.easeInOut(duration: 0.2), value: suggestEasy)
        .onAppear(perform: loadHealth)
    }

    @ViewBuilder private var verdict: some View {
        if suggestEasy {
            Card {
                Toggle(isOn: $acceptEasy) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Leichter Tag").font(.app(17, .semibold))
                        Text("10 % weniger Gewicht, ein Satz weniger pro Übung. Muskeln wachsen in der Erholung.")
                            .font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                }
            }
        } else {
            Text(score == 0 ? "Guter Tag, um die obere Wiederholungszahl zu schaffen." : "Training wie geplant.")
                .font(.app(15)).foregroundStyle(Theme.secondary)
        }
    }

    private func question(_ title: String, _ options: [String], _ value: Binding<Int>, hint: String? = nil) -> some View {
        Card {
            CardTitle(text: title)
            ChoiceRow(options: options.enumerated().map { (value: $0.offset, label: $0.element) },
                      selection: value.wrappedValue, height: 52) { value.wrappedValue = $0 }
            if let hint {
                Text(hint).font(.app(14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Schlaf und Erholung von der Uhr (über Apple Health) vorausfüllen. Du kannst alles noch ändern.
    private func loadHealth() {
        guard !loaded, !DemoData.isEnabled else { return }
        loaded = true
        health.lastNightSleep { seconds in
            guard let seconds else { return }
            let h = Int(seconds) / 3600, m = (Int(seconds) % 3600) / 60
            sleep = seconds >= 7 * 3600 ? 0 : (seconds >= 6 * 3600 ? 1 : 2)
            sleepText = "Laut Uhr \(h) h \(m) Min. geschlafen."
        }
        health.recovery { hrv, hrvAvg, rhr, rhrAvg in
            // HRV deutlich unter Schnitt oder Ruhepuls deutlich darüber = schlechtere Erholung.
            var minus = 0, plus = 0
            var parts: [String] = []
            if let hrv, let hrvAvg, hrvAvg > 0 {
                let d = (hrv - hrvAvg) / hrvAvg
                if d < -0.15 { minus += 1 } else if d > 0.10 { plus += 1 }
                parts.append("HRV \(Int(hrv)) ms (Schnitt \(Int(hrvAvg)))")
            }
            if let rhr, let rhrAvg {
                let d = rhr - rhrAvg
                if d > 4 { minus += 1 } else if d < -2 { plus += 1 }
                parts.append("Ruhepuls \(Int(rhr)) (Schnitt \(Int(rhrAvg)))")
            }
            guard !parts.isEmpty else { return }
            let verdict: String
            if minus >= 1 {
                verdict = "Eher wenig erholt"
                energy = max(energy, minus >= 2 ? 2 : 1)
            } else if plus >= 1 {
                verdict = "Gut erholt"
            } else {
                verdict = "Normal erholt"
                energy = max(energy, 1)
            }
            recoveryText = "\(verdict): " + parts.joined(separator: ", ") + ". Schätzung, kein medizinischer Wert."
        }
    }
}
