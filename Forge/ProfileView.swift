import SwiftUI

/// Profil: Körper oben, darunter die Einstellungen als eigene Seiten.
struct ProfileView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    @State private var path = NavigationPath()
    @State private var adding = false

    enum Dest: String, Hashable { case entries, scans, training, food, health, backup, app }

    var body: some View {
        NavigationStack(path: $path) {
            Page(title: "Profil") {
                weightCard
                Card(padding: 8, spacing: 0) {
                    link(.scans, "figure.arms.open", "Körper-Check",
                         store.bodyScans.isEmpty ? "Fotos und Vorher/Nachher" : "\(store.bodyScans.count) gespeichert")
                }
                SectionTitle(text: "Einstellungen")
                Card(padding: 8, spacing: 0) {
                    link(.training, "calendar", "Training", trainingSummary)
                    link(.food, "fork.knife", "Ernährung und Körperdaten", "Ziel +\(store.settings.surplus) kcal")
                    link(.health, "heart.fill", "Apple Health", health.totalToday > 0 ? "Verbunden" : "Noch keine Daten")
                    link(.backup, "externaldrive.fill", "Datensicherung", AppStore.lastBackupExport.map { "Letztes Backup: \(Fmt.dayFormatter.string(from: $0))" } ?? "Noch kein Backup ausserhalb der App")
                    link(.app, "app.badge", "App erneuern", AppExpiry.daysLeft.map { "Noch \(max($0, 0)) Tag\($0 == 1 ? "" : "e") gültig" } ?? "Gültigkeit unbekannt")
                }
                HStack {
                    Stat(value: "\(store.logs.count)", label: "Trainings")
                    Stat(value: "\(store.plans.count)", label: "Pläne")
                    Stat(value: "\(store.allExercises.count)", label: "Übungen")
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Dest.self) { dest in
                switch dest {
                case .entries: BodyEntriesView()
                case .scans: BodyScanListView()
                case .training: TrainingSettingsView()
                case .food: FoodSettingsView()
                case .health: HealthSettingsView()
                case .backup: BackupView()
                case .app: AppInfoView()
                }
            }
            .sheet(isPresented: $adding) { BodyEntryView { store.body.append($0) } }
            .onAppear {
                if DemoData.isEnabled, path.isEmpty, let d = UserDefaults.standard.string(forKey: "demoProfile").flatMap(Dest.init(rawValue:)) {
                    path.append(d)
                }
                if DemoData.wants("demoBodyEntry") { adding = true }
            }
        }
    }

    private var trainingSummary: String {
        let days = Fmt.weekOrder.filter { store.settings.trainingDays.contains($0) }.map { Fmt.weekdayShort[$0] }
        return days.isEmpty ? "Keine Tage gewählt" : days.joined(separator: ", ")
    }

    private var weightCard: some View {
        let points = store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        return Card(spacing: 14) {
            if let last = points.last?.weight {
                Button { path.append(Dest.entries) } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        CardTitle(text: "Körpergewicht", trailing: "Alle Einträge", chevron: true)
                        Stat(value: Fmt.weight(last), unit: "kg",
                             label: points.count > 1 ? "\(Fmt.signed(last - (points.first?.weight ?? last))) kg seit dem ersten Eintrag" : "zuletzt eingetragen",
                             size: 44)
                        if points.count > 1 { WeightChart(points: points).frame(height: 150) }
                    }
                }
                .buttonStyle(RowButtonStyle())
            } else {
                CardTitle(text: "Körpergewicht")
                Text("Trag dein Gewicht 1 bis 2 Mal pro Woche ein. Dann siehst du, ob du genug isst, um Muskeln aufzubauen.")
                    .font(.app(15)).foregroundStyle(Theme.secondary)
            }
            Button { adding = true } label: { Label("Gewicht eintragen", systemImage: "plus") }.buttonStyle(PrimaryButtonStyle(height: 52))
        }
    }

    private func link(_ dest: Dest, _ icon: String, _ title: String, _ detail: String) -> some View {
        NavigationLink(value: dest) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.accentText)
                    .frame(width: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.app(16, .medium))
                    Text(detail).font(.app(14)).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 8)
                Chevron()
            }
            .padding(.horizontal, 8).frame(minHeight: 60)
        }
        .buttonStyle(RowButtonStyle())
    }
}

// MARK: - Körperwerte

private struct BodyEntriesView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section {
                ForEach(store.body.sorted { $0.date > $1.date }) { e in
                    HStack {
                        Text(Fmt.dayFormatter.string(from: e.date)).font(.app(15)).foregroundStyle(Theme.secondary)
                        Spacer()
                        Text([e.weight.map { "\(Fmt.weight($0)) kg" }, e.arm.map { "Arm \(Fmt.weight($0))" },
                              e.waist.map { "Bauch \(Fmt.weight($0))" }].compactMap { $0 }.joined(separator: " · "))
                            .font(.app(15, .semibold)).monospacedDigit()
                    }
                    .listRowBackground(Theme.surface)
                    .swipeActions {
                        Button("Löschen", role: .destructive) { store.body.removeAll { $0.id == e.id } }
                    }
                }
            } header: {
                Text("Einträge").font(.display(36)).foregroundStyle(.primary).textCase(nil)
                    .accessibilityAddTraits(.isHeader).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 14, trailing: 0))
            } footer: {
                Text("Nach links wischen zum Löschen.")
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BodyEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore
    var onSave: (BodyEntry) -> Void
    @State private var date = Date()
    @State private var weight: Double?
    @State private var arm: Double?
    @State private var waist: Double?

    var body: some View {
        NavigationStack {
            Page {
                HStack {
                    Text("Datum").font(.app(16))
                    Spacer()
                    DatePicker("Datum", selection: $date, in: ...Date(), displayedComponents: .date).labelsHidden()
                }
                .padding(.horizontal, 14).frame(minHeight: 50).control()
                NumberField(label: "Gewicht", unit: "kg", value: $weight)
                NumberField(label: "Armumfang", unit: "cm", value: $arm)
                NumberField(label: "Bauchumfang", unit: "cm", value: $waist)
                Text("Wiege dich am besten morgens nach dem Aufstehen. Dann sind die Werte vergleichbar.")
                    .font(.app(14)).foregroundStyle(Theme.secondary).padding(.top, 4)
                Button("Sichern") { onSave(BodyEntry(date: date, weight: weight, arm: arm, waist: waist)); dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(weight == nil && arm == nil && waist == nil)
                    .padding(.top, 8)
            }
            .navigationTitle("Eintragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .onAppear { if weight == nil { weight = store.latestWeight } }
        }
        .presentationDetents([.medium, .large])
    }
}
