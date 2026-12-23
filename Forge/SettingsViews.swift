import SwiftUI
import UniformTypeIdentifiers

// Einstellungsseiten, geöffnet aus dem Profil.

struct TrainingSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Page(title: "Training") {
            TrainingDaysCard()
            Card {
                Stepper(value: $store.settings.defaultRest, in: 30...600, step: 15) {
                    ValueRow(label: "Pause bei neuen Übungen", value: "\(Fmt.duration(TimeInterval(store.settings.defaultRest))) Min.")
                }
                Text("Gilt nur für Übungen, die du selbst zu einem Plan hinzufügst. Die Pausen in Tag A, B und C stehen im Plan.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            Card {
                Toggle("Wochenbericht am Sonntag um 18:00", isOn: $store.settings.weeklyReport).font(.app(16))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FoodSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Page(title: "Ernährung und Körperdaten") {
            Card {
                CardTitle(text: "Körperdaten")
                NumberField(label: "Grösse", unit: "cm", value: $store.settings.heightCm, decimals: false)
                NumberField(label: "Geburtsjahr", value: birthYear, decimals: false)
                ChoiceRow(options: [("m", "Mann"), ("w", "Frau")], selection: store.settings.sex) { store.settings.sex = $0 }
                Text("Damit schätzt FORGE deinen Verbrauch, solange Apple Health noch zu wenig Daten hat.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            Card {
                CardTitle(text: "Ziele")
                Stepper(value: $store.settings.surplus, in: 0...1200, step: 50) {
                    ValueRow(label: "Extra zum Aufbauen", value: "\(store.settings.surplus) kcal")
                }
                Stepper(value: $store.settings.waterGoal, in: 1000...5000, step: 250) {
                    ValueRow(label: "Wasser pro Tag", value: "\(Fmt.weight(Double(store.settings.waterGoal) / 1000)) L")
                }
            }
            FoodInboxCard()
            Card { Toggle("Um 20:00 ans Essen erinnern", isOn: $store.settings.mealReminder).font(.app(16)) }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Jahreszahl als Zahlenfeld; während dem Tippen („20“, „200“) wird noch nichts übernommen.
    private var birthYear: Binding<Double?> {
        Binding(get: { store.settings.birthYear.map(Double.init) },
                set: { new in
                    guard let new else { store.settings.birthYear = nil; return }
                    if new >= 1900 && new <= 2100 { store.settings.birthYear = Int(new) }
                })
    }
}

struct HealthSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager

    var body: some View {
        let connected = health.totalToday > 0
        Page(title: "Apple Health") {
            Notice(icon: connected ? "checkmark.circle.fill" : "heart.slash", title: connected ? "Verbunden" : "Noch keine Daten",
                   text: connected ? "Heute \(Fmt.number(health.totalToday)) kcal gelesen."
                                   : "Entweder fehlt die Erlaubnis oder die Uhr hat heute noch nichts gemessen.",
                   tint: connected ? Theme.accentText : Theme.warning) {
                Button("Health-App öffnen") {
                    health.requestAccess()
                    if let url = URL(string: "x-apple-health://") { UIApplication.shared.open(url) }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Card {
                Toggle("Trainings in Apple Health speichern", isOn: $store.settings.saveToHealth).font(.app(16))
                Text("Sie erscheinen als Krafttraining, auch in der Fitness-App. Nimmst du gleichzeitig mit der Training-App auf der Uhr auf, schalte das aus. Sonst zählt jedes Training doppelt.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            Card {
                CardTitle(text: "Erlaubnisse ändern")
                Text("In der Health-App oben rechts auf dein Profilbild tippen, dann Apps, dann FORGE.")
                    .font(.app(15)).foregroundStyle(Theme.secondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { health.refresh() }
    }
}

struct BackupView: View {
    @EnvironmentObject private var store: AppStore
    @State private var backups: [Storage.Backup] = []
    @State private var exportFile: URL?
    @State private var importing = false
    @State private var restoring: Storage.Backup?
    @State private var message: String?

    var body: some View {
        Page(title: "Datensicherung") {
            if store.saveFailed {
                Notice(icon: "exclamationmark.triangle.fill", title: "Speichern hat nicht geklappt",
                       text: "Wahrscheinlich ist der iPhone-Speicher voll.", tint: Theme.warning)
            }
            Card {
                CardTitle(text: "Backup ausserhalb der App")
                Text("Deine Daten liegen nur auf diesem iPhone. Löschst du die App, sind sie weg. Sichere darum ab und zu ein Backup in iCloud Drive. Fotos sind nicht dabei.")
                    .font(.app(15)).foregroundStyle(Theme.secondary)
                if let exportFile {
                    ShareLink(item: exportFile) { Label("Backup sichern oder teilen", systemImage: "square.and.arrow.up") }
                        .buttonStyle(PrimaryButtonStyle(height: 52))
                    Text("Wähle „In Dateien sichern“ und dann iCloud Drive.").font(.app(14)).foregroundStyle(Theme.secondary)
                } else {
                    Button { exportFile = store.makeBackupFile() } label: { Label("Backup erstellen", systemImage: "externaldrive.fill.badge.plus") }
                        .buttonStyle(PrimaryButtonStyle(height: 52))
                }
                Button { importing = true } label: { Label("Backup-Datei laden", systemImage: "square.and.arrow.down") }
                    .buttonStyle(SecondaryButtonStyle())
                if let last = AppStore.lastBackupExport {
                    Text("Zuletzt erstellt: \(Fmt.dayFormatter.string(from: last))").font(.app(14)).foregroundStyle(Theme.secondary)
                }
            }
            Card(spacing: 4) {
                CardTitle(text: "Automatische Kopien")
                Text("FORGE legt jeden Tag, an dem du die App öffnest, eine Kopie auf dem iPhone ab.")
                    .font(.app(15)).foregroundStyle(Theme.secondary).padding(.bottom, 6)
                if backups.isEmpty { Text("Noch keine Kopie.").font(.app(15)) }
                ForEach(backups) { b in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(b.title).font(.app(16, .medium))
                            Text("\(Fmt.dayFormatter.string(from: b.date)) · \(b.workouts) Trainings").font(.app(14)).foregroundStyle(Theme.secondary)
                        }
                        Spacer(minLength: 8)
                        Button("Laden") { restoring = b }.font(.app(15, .semibold)).frame(minWidth: 60, minHeight: 48)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task { backups = await Task.detached { Storage.backups() }.value }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let file) = result { restore(file) } else { message = "Die Datei konnte nicht geöffnet werden." }
        }
        .confirmationDialog("Diese Kopie laden?", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }),
                            titleVisibility: .visible, presenting: restoring) { b in
            Button("Laden (\(b.workouts) Trainings)") { restore(b.url) }
        } message: { _ in
            Text("Der jetzige Stand wird vorher gesichert. Du kannst also zurück.")
        }
        .alert("Backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    private func restore(_ url: URL) {
        do {
            message = try store.restoreBackup(from: url)
            backups = Storage.backups()
        } catch {
            message = "Diese Datei ist kein lesbares FORGE-Backup. Es wurde nichts geändert."
        }
    }
}

struct AppInfoView: View {
    var body: some View {
        Page(title: "App erneuern") {
            Card {
                if let end = AppExpiry.expirationDate {
                    let days = max(AppExpiry.daysLeft ?? 0, 0)
                    Stat(value: "\(days)", unit: days == 1 ? "Tag" : "Tage",
                         label: "gültig bis \(end.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute().locale(Fmt.locale)))", size: 44)
                    ProgressTrack(value: Double(days) / 7, color: days <= 1 ? Theme.warning : Theme.accent)
                } else {
                    Text("Das Ablaufdatum ist hier nicht lesbar.").font(.app(15)).foregroundStyle(Theme.secondary)
                }
                Text("Mit der gratis Apple-ID läuft die App immer 7 Tage. Zum Erneuern: iPhone mit dem Mac verbinden und in Xcode auf ▶ drücken. Deine Daten bleiben.")
                    .font(.app(15)).foregroundStyle(Theme.secondary)
            }
            if let team = AppExpiry.teamID {
                Card {
                    HStack {
                        ValueRow(label: "Team-ID", value: team)
                        IconButton(icon: "doc.on.doc", label: "Team-ID kopieren") { UIPasteboard.general.string = team }
                    }
                    Text("Nur nötig, falls ein Update in Xcode nach dem Team fragt.").font(.app(14)).foregroundStyle(Theme.secondary)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
