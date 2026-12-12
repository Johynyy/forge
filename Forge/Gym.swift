import SwiftUI

/// Ein Gerät im eigenen Gym (aus den Fotos). Wird gespeichert und ist im Profil änderbar.
struct GymMachine: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var brand: String
    var room: String
    /// "Scheiben", "Steckgewicht" oder "Frei".
    var kind: String
    /// Gewicht, das das Gerät ohne Scheiben schon hat (Schlitten, Hebelarm). nil = unbekannt.
    var startWeight: Double?
    /// Kleinster Gewichtsschritt an diesem Gerät (nil = Standard der Übung).
    var increment: Double?
    var exerciseIds: [String]
    /// Ganze Gerätegruppen, z. B. "KH" = alle Kurzhantel-Übungen.
    var equipmentCodes: [String]
    var unsure: Bool
    var note: String

    var title: String { brand.isEmpty ? name : "\(brand) \(name)" }

    func covers(_ ex: Exercise) -> Bool {
        exerciseIds.contains(ex.id) || equipmentCodes.contains { Equipment.fromCode($0) == ex.equipment && $0 != "S" }
    }
}

enum GymDefaults {
    /// Geräte aus Forge/MyGym.txt (aus deinen Gym-Fotos).
    static func load() -> [GymMachine] {
        guard let url = Bundle.main.url(forResource: "MyGym", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { raw in
            let line = String(raw)
            guard !line.hasPrefix("#"), !line.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
            guard f.count >= 11 else { return nil }
            func list(_ s: String) -> [String] { s.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
            return GymMachine(id: f[0], name: f[1], brand: f[2], room: f[3], kind: f[4],
                              startWeight: Double(f[5]), increment: Double(f[6]),
                              exerciseIds: list(f[7]).map(ExerciseLibrary.slug),
                              equipmentCodes: list(f[8]), unsure: f[9] == "1", note: f[10])
        }
    }
}

// MARK: - Mein Gym (Liste)

struct MyGymView: View {
    @EnvironmentObject var store: AppStore
    @State private var editing: GymMachine?
    @State private var confirmReset = false

    private var rooms: [String] {
        var seen: [String] = []
        for m in store.gym where !seen.contains(m.room) { seen.append(m.room) }
        return seen
    }

    var body: some View {
        List {
            Section {
                Text("Geräte aus deinen Fotos. Bei Geräten mit Scheiben steht das Startgewicht dabei: So viel wiegt das Gerät schon ohne Scheiben. Trag im Training nur die aufgelegten Scheiben ein, FORGE zeigt dir das Gesamtgewicht.")
                    .font(.app(13)).foregroundStyle(.secondary)
            }
            ForEach(rooms, id: \.self) { room in
                Section(room) {
                    ForEach(store.gym.filter { $0.room == room }) { m in
                        Button { editing = m } label: { row(m) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { idx in
                        let ids = idx.map { store.gym.filter { $0.room == room }[$0].id }
                        store.gym.removeAll { ids.contains($0.id) }
                    }
                }
            }
            Section {
                Button { editing = GymMachine(id: UUID().uuidString, name: "", brand: "", room: rooms.first ?? "Mein Gym", kind: "Scheiben",
                                             startWeight: nil, increment: nil, exerciseIds: [], equipmentCodes: [], unsure: false, note: "") } label: {
                    Label("Gerät hinzufügen", systemImage: "plus")
                }
                Button("Liste aus den Fotos wiederherstellen", role: .destructive) { confirmReset = true }
            }
        }
        .navigationTitle("Mein Gym")
        .sheet(item: $editing) { m in
            GymMachineEditor(machine: m) { saved in
                if let i = store.gym.firstIndex(where: { $0.id == saved.id }) { store.gym[i] = saved } else { store.gym.append(saved) }
            }
        }
        .confirmationDialog("Deine Änderungen an der Geräteliste gehen verloren.", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Wiederherstellen", role: .destructive) { store.gym = GymDefaults.load() }
        }
    }

    private func row(_ m: GymMachine) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: m.kind == "Steckgewicht" ? "square.stack.3d.up.fill" : (m.kind == "Scheiben" ? "circle.circle.fill" : "dumbbell.fill"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 34, height: 34)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(m.title).font(.app(15, .bold))
                HStack(spacing: 6) {
                    Text(m.kind).font(.app(12)).foregroundStyle(.secondary)
                    if let s = m.startWeight {
                        Text("Start \(Fmt.weight(s)) kg").font(.app(12, .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.25), in: Capsule())
                    }
                    if m.unsure {
                        Text("unsicher").font(.app(12, .bold)).foregroundStyle(Theme.carbs)
                    }
                }
                if !m.note.isEmpty {
                    Text(m.note).font(.app(12)).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

/// Gerät bearbeiten: Name, Marke, Raum, Startgewicht, Schritt, Übungen.
struct GymMachineEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var machine: GymMachine
    var onSave: (GymMachine) -> Void
    @State private var picking = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Gerät") {
                    TextField("Name, z. B. Beinpresse 45°", text: $machine.name)
                    TextField("Marke (optional)", text: $machine.brand)
                    TextField("Raum", text: $machine.room)
                    Picker("Art", selection: $machine.kind) {
                        Text("Scheiben").tag("Scheiben")
                        Text("Steckgewicht").tag("Steckgewicht")
                        Text("Frei").tag("Frei")
                    }
                }
                Section {
                    HStack {
                        Text("Startgewicht")
                        Spacer()
                        TextField("unbekannt", value: $machine.startWeight, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 100)
                        Text("kg").foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Kleinster Schritt")
                        Spacer()
                        TextField("Standard", value: $machine.increment, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 100)
                        Text("kg").foregroundStyle(.secondary)
                    }
                    Toggle("Unsicher erkannt", isOn: $machine.unsure)
                } footer: {
                    Text("Startgewicht: steht oft auf dem Schild, z. B. „Start 20.4 kg“ oder „Resistance when unloaded: 62 kg“.")
                }
                Section("Übungen an diesem Gerät") {
                    ForEach(machine.exerciseIds, id: \.self) { id in
                        Text(store.exercise(id)?.name ?? id)
                    }
                    .onDelete { machine.exerciseIds.remove(atOffsets: $0) }
                    Button { picking = true } label: { Label("Übungen hinzufügen", systemImage: "plus") }
                }
                Section("Notiz") {
                    TextField("z. B. Sitz auf Stufe 4", text: $machine.note, axis: .vertical)
                }
            }
            .navigationTitle(machine.name.isEmpty ? "Neues Gerät" : machine.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if machine.name.trimmingCharacters(in: .whitespaces).isEmpty { machine.name = "Gerät" }
                        onSave(machine); dismiss()
                    }.bold()
                }
            }
            .sheet(isPresented: $picking) {
                NavigationStack {
                    ExercisePickerView(selectionMode: true) { ids in
                        for id in ids where !machine.exerciseIds.contains(id) { machine.exerciseIds.append(id) }
                    }
                }
            }
        }
    }
}
