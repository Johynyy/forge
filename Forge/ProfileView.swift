import SwiftUI
import Charts

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @State private var adding = false

    private var entries: [BodyEntry] { store.body.sorted { $0.date > $1.date } }
    private var weightPoints: [BodyEntry] { store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HeadlineText(text: "Profil", size: 36)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
                }

                Section {
                    if weightPoints.count >= 2 {
                        Chart(weightPoints) { e in
                            LineMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Color.primary)
                                .lineStyle(StrokeStyle(lineWidth: 3))
                            PointMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                                .foregroundStyle(Theme.accent)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 180)
                        .padding(.vertical, 8)
                        if let first = weightPoints.first?.weight, let last = weightPoints.last?.weight {
                            Text("Seit Beginn: \(last - first >= 0 ? "+" : "")\(Fmt.weight(((last - first) * 10).rounded() / 10)) kg")
                                .font(.app(15, .bold))
                        }
                    }
                    Button { adding = true } label: { Label("Gewicht & Masse eintragen", systemImage: "plus").font(.app(16, .bold)) }
                    ForEach(entries.prefix(20)) { e in
                        HStack {
                            Text(Fmt.dayFormatter.string(from: e.date)).font(.app(15))
                            Spacer()
                            Text([e.weight.map { "\(Fmt.weight($0)) kg" },
                                  e.arm.map { "Arm \(Fmt.weight($0))" },
                                  e.waist.map { "Bauch \(Fmt.weight($0))" }].compactMap { $0 }.joined(separator: " · "))
                                .font(.app(15, .bold))
                        }
                    }
                    .onDelete { idx in
                        let ids = idx.map { entries[$0].id }
                        store.body.removeAll { ids.contains($0.id) }
                    }
                } header: { Text("Körper").font(.app(13, .bold)) }

                Section {
                    Stepper("Standard-Pause: \(Fmt.duration(TimeInterval(store.settings.defaultRest)))",
                            value: $store.settings.defaultRest, in: 30...600, step: 15)
                    HStack {
                        Text("Grösse (cm)")
                        Spacer()
                        TextField("180", value: $store.settings.heightCm, format: .number)
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 80)
                    }
                    HStack {
                        Text("Geburtsjahr")
                        Spacer()
                        TextField("2000", value: $store.settings.birthYear, format: .number.grouping(.never))
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 80)
                    }
                    Button("Apple Health erneut verbinden") { health.requestAccess() }
                } header: { Text("Einstellungen").font(.app(13, .bold)) }
                  footer: { Text("Grösse und Geburtsjahr braucht die Ernährung (Version 2), um deinen Kalorienbedarf als Hardgainer zu berechnen.").font(.app(12)) }

                Section {
                    if let exp = AppExpiry.expirationDate {
                        LabeledContent("Läuft ab am", value: exp.formatted(date: .abbreviated, time: .shortened))
                        Text("Erneuern: Mac öffnen → iPhone verbinden → in Xcode ▶︎ drücken. Deine Daten bleiben erhalten.")
                            .font(.app(13)).foregroundStyle(.secondary)
                    } else {
                        Text("Ablaufdatum nicht lesbar (z. B. im Simulator).").font(.app(13)).foregroundStyle(.secondary)
                    }
                    LabeledContent("Trainings gespeichert", value: "\(store.logs.count)")
                    LabeledContent("Übungen", value: "\(store.allExercises.count)")
                } header: { Text("App").font(.app(13, .bold)) }
            }
            .font(.app(16))
            .sheet(isPresented: $adding) { BodyEntryView { store.body.append($0) } }
        }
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
