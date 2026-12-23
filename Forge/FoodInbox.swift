import EventKit
import SwiftUI

/// Essens-Eingang: Claude legt auf dem iPhone eine Erinnerung an, FORGE trägt sie als Mahlzeit ein und hakt sie ab.
/// Alles bleibt auf dem Gerät. Andere Erinnerungen werden nicht angefasst.
final class FoodInbox: ObservableObject {
    enum Access { case off, on, denied }

    @Published private(set) var access: Access = .off
    private let events = EKEventStore()
    private var observer: NSObjectProtocol?
    private var running = false
    /// Seit dem Start eingetragen. Verhindert doppelte Einträge, solange das Speichern noch nicht bestätigt ist.
    private var taken = Set<String>()
    /// Schon übernommen und gespeichert, falls das Abhaken einmal nicht klappt.
    private var done: [String] {
        get { UserDefaults.standard.stringArray(forKey: "foodInboxDone") ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(200)), forKey: "foodInboxDone") }
    }

    init() { updateAccess() }

    private func updateAccess() {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: access = .on
        case .notDetermined: access = .off
        default: access = .denied
        }
    }

    /// Fragt iOS um Erlaubnis (nur beim Einschalten).
    func turnOn(_ store: AppStore) {
        events.requestFullAccessToReminders { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.updateAccess()
                self?.collect(into: store)
            }
        }
    }

    /// Holt neue Mahlzeiten ab: beim Öffnen der App und sobald sich die Erinnerungen ändern.
    func collect(into store: AppStore) {
        updateAccess()
        guard access == .on, store.ready, !running, !DemoData.isEnabled else { return }
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: events, queue: .main) { [weak self, weak store] _ in
                if let store { self?.collect(into: store) }
            }
        }
        running = true
        let open = events.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        events.fetchReminders(matching: open) { [weak self] found in
            DispatchQueue.main.async {
                guard let self else { return }
                self.running = false
                self.take(found ?? [], into: store)
            }
        }
    }

    private func take(_ reminders: [EKReminder], into store: AppStore) {
        var meals: [EKReminder] = []
        for r in reminders {
            guard let food = FoodImport.parse(reminder: r.title ?? "", notes: r.notes) else { continue }
            meals.append(r)
            let id = r.calendarItemIdentifier
            guard !done.contains(id), taken.insert(id).inserted else { continue }
            let created = r.creationDate ?? Date()
            store.saveFood(food.entry(due: FoodImport.mealTime(r.dueDateComponents, created: created), created: created))
        }
        guard !meals.isEmpty else { return }
        // Zuerst speichern, dann abhaken: Klappt das Speichern nicht (z. B. Speicher voll), bleibt die Erinnerung offen.
        store.flush()
        DispatchQueue.main.async { [weak self, weak store] in
            guard let self, let store, !store.saveFailed else { return }
            self.tickOff(meals)
        }
    }

    private func tickOff(_ meals: [EKReminder]) {
        done += meals.map(\.calendarItemIdentifier).filter { !done.contains($0) }
        for r in meals {
            r.isCompleted = true
            try? events.save(r, commit: false)
        }
        try? events.commit()
    }
}

/// Erklärt und schaltet den Eingang ein. Steht beim Eintragen und in den Einstellungen.
struct FoodInboxCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var inbox: FoodInbox
    @State private var copied = false

    var body: some View {
        Card {
            CardTitle(text: "Foto an Claude", trailing: inbox.access == .on ? "Eingeschaltet" : nil)
            switch inbox.access {
            case .on:
                Text("Schick Claude auf dem iPhone ein Foto vom Essen. Claude legt eine Erinnerung an, FORGE trägt sie beim nächsten Öffnen ein.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
                Button { copy() } label: {
                    Label(copied ? "Kopiert" : "Anleitung für Claude kopieren", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(SecondaryButtonStyle())
                Text("Einmal nötig: Füge die Anleitung in Claude ein, damit Claude das Format kennt.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            case .off:
                Text("Schick Claude ein Foto vom Essen, und es steht hier, ohne dass du etwas eintippst. FORGE liest dafür deine Erinnerungen.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
                Button("Einschalten") { inbox.turnOn(store) }.buttonStyle(SecondaryButtonStyle())
            case .denied:
                Text("FORGE darf deine Erinnerungen nicht lesen. Erlaube in den iPhone-Einstellungen bei FORGE den vollen Zugriff auf Erinnerungen.")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
                Button("Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private func copy() {
        UIPasteboard.general.string = FoodImport.instructions
        withAnimation(.snappy) { copied = true }
    }
}
