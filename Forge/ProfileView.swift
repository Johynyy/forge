import SwiftUI
import Charts

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @State private var adding = false
    @State private var showAllEntries = false

    private var entries: [BodyEntry] { store.body.sorted { $0.date > $1.date } }
    private var weightPoints: [BodyEntry] { store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HeadlineText(text: "Profil", size: 36)
                        .padding(.top, 8)

                    // Körper
                    Card {
                        SectionTitle(text: "Körpergewicht")
                        if let last = weightPoints.last?.weight {
                            HStack(alignment: .firstTextBaseline) {
                                BigNumber(value: Fmt.weight(last), unit: "kg", size: 40)
                                Spacer()
                                if let first = weightPoints.first?.weight, weightPoints.count >= 2 {
                                    let diff = ((last - first) * 10).rounded() / 10
                                    Text("\(diff >= 0 ? "+" : "")\(Fmt.weight(diff)) kg seit Start")
                                        .font(.app(13, .bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .foregroundStyle(diff >= 0 ? Theme.onAccent : .white)
                                        .background(diff >= 0 ? Theme.accent : Theme.danger.opacity(0.85), in: Capsule())
                                }
                            }
                        } else {
                            Text("Trag dein Gewicht ein. Als Hardgainer ist das deine wichtigste Zahl: Steigt sie nicht, isst du zu wenig.")
                                .font(.app(14)).foregroundStyle(.secondary)
                        }
                        if weightPoints.count >= 2 {
                            let ws = weightPoints.compactMap(\.weight)
                            let lo = ((ws.min() ?? 0) - 1).rounded(.down)
                            let hi = ((ws.max() ?? 1) + 1).rounded(.up)
                            Chart(weightPoints) { e in
                                AreaMark(x: .value("Datum", e.date), yStart: .value("kg", lo), yEnd: .value("kg", e.weight ?? lo))
                                    .interpolationMethod(.monotone)
                                    .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.35), Theme.accent.opacity(0)], startPoint: .top, endPoint: .bottom))
                                LineMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                                    .interpolationMethod(.monotone)
                                    .foregroundStyle(Theme.accent)
                                    .lineStyle(StrokeStyle(lineWidth: 3))
                            }
                            .chartYScale(domain: lo...hi)
                            .frame(height: 160)
                        }
                        Button { adding = true } label: { Label("Gewicht & Masse eintragen", systemImage: "plus") }
                            .buttonStyle(AccentButtonStyle())
                    }

                    if !entries.isEmpty {
                        Card {
                            SectionTitle(text: "Einträge", trailing: "lange drücken zum Löschen")
                            ForEach(entries.prefix(showAllEntries ? 100 : 5)) { e in
                                HStack {
                                    Text(Fmt.dayFormatter.string(from: e.date)).font(.app(15))
                                    Spacer()
                                    Text([e.weight.map { "\(Fmt.weight($0)) kg" },
                                          e.arm.map { "Arm \(Fmt.weight($0))" },
                                          e.waist.map { "Bauch \(Fmt.weight($0))" }].compactMap { $0 }.joined(separator: " · "))
                                        .font(.app(15, .bold))
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                                .contextMenu {
                                    Button(role: .destructive) { store.body.removeAll { $0.id == e.id } } label: { Label("Löschen", systemImage: "trash") }
                                }
                            }
                            if entries.count > 5 {
                                Button(showAllEntries ? "Weniger anzeigen" : "Alle \(entries.count) anzeigen") { showAllEntries.toggle() }
                                    .font(.app(14, .bold))
                            }
                        }
                    }

                    // Einstellungen
                    Card {
                        SectionTitle(text: "Einstellungen")
                        HStack {
                            Text("Standard-Pause").font(.app(16))
                            Spacer()
                            Text(Fmt.duration(TimeInterval(store.settings.defaultRest))).font(.app(16, .bold)).monospacedDigit()
                            Stepper("", value: $store.settings.defaultRest, in: 30...600, step: 15).labelsHidden()
                        }
                        Divider()
                        HStack {
                            Text("Grösse (cm)").font(.app(16))
                            Spacer()
                            TextField("z. B. 180", value: $store.settings.heightCm, format: .number)
                                .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                                .font(.app(16, .bold))
                        }
                        Divider()
                        HStack {
                            Text("Geburtsjahr").font(.app(16))
                            Spacer()
                            TextField("z. B. 2005", value: $store.settings.birthYear, format: .number.grouping(.never))
                                .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                                .font(.app(16, .bold))
                        }
                        Divider()
                        Button { health.requestAccess() } label: {
                            HStack {
                                Image(systemName: "heart.fill").foregroundStyle(Theme.heart)
                                Text("Apple Health erneut verbinden").font(.app(16))
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        Text("Grösse und Geburtsjahr braucht die Ernährung (Version 2), um deinen Kalorienbedarf als Hardgainer zu berechnen.")
                            .font(.app(12)).foregroundStyle(.secondary)
                    }

                    // App
                    Card {
                        SectionTitle(text: "App")
                        if let exp = AppExpiry.expirationDate {
                            let days = AppExpiry.daysLeft ?? 0
                            HStack(alignment: .firstTextBaseline) {
                                BigNumber(value: "\(max(days, 0))", unit: days == 1 ? "Tag gültig" : "Tage gültig", size: 30)
                                Spacer()
                                Text(exp.formatted(date: .abbreviated, time: .shortened)).font(.app(13)).foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(max(0, min(7, days))), total: 7).tint(days <= 1 ? Theme.danger : Theme.accent)
                            Text("Erneuern: Mac öffnen → iPhone verbinden → in Xcode ▶︎ drücken. Deine Daten bleiben erhalten.")
                                .font(.app(13)).foregroundStyle(.secondary)
                        } else {
                            Text("Ablaufdatum nicht lesbar (z. B. im Simulator).").font(.app(13)).foregroundStyle(.secondary)
                        }
                        Divider()
                        HStack {
                            infoStat("\(store.logs.count)", "Trainings")
                            infoStat("\(store.plans.count)", "Pläne")
                            infoStat("\(store.allExercises.count)", "Übungen")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $adding) { BodyEntryView { store.body.append($0) } }
        }
    }

    private func infoStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.app(20, .heavy, italic: true))
            Text(label).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct BodyEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    var onSave: (BodyEntry) -> Void
    @State private var date = Date()
    @State private var weight: Double?
    @State private var arm: Double?
    @State private var waist: Double?

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Datum", selection: $date, displayedComponents: .date)
                field("Gewicht (kg)", $weight)
                field("Armumfang (cm)", $arm)
                field("Bauchumfang (cm)", $waist)
                Section {
                    Text("Tipp: Immer morgens nach dem Aufstehen wiegen, dann sind die Werte vergleichbar.")
                        .font(.app(13)).foregroundStyle(.secondary)
                }
            }
            .font(.app(16))
            .navigationTitle("Eintragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(BodyEntry(date: date, weight: weight, arm: arm, waist: waist)); dismiss()
                    }
                    .disabled(weight == nil && arm == nil && waist == nil)
                }
            }
            .onAppear { weight = store.latestWeight }
        }
    }

    private func field(_ label: String, _ value: Binding<Double?>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("–", value: value, format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
        }
    }
}
