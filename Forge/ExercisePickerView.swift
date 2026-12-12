import SwiftUI

struct ExercisePickerView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let selectionMode: Bool
    var onDone: ([String]) -> Void

    @State private var query = ""
    @State private var region: MuscleRegion?
    @State private var equipment: Equipment?
    @State private var selected: [String] = []
    @State private var info: Exercise?
    @State private var creating = false
    @AppStorage("pickerOnlyMyGym") private var onlyMyGym = false

    private var filtered: [Exercise] {
        store.allExercises.filter { ex in
            (region == nil || ex.primary.contains { $0.region == region }) &&
            (equipment == nil || ex.equipment == equipment) &&
            (!onlyMyGym || store.inMyGym(ex)) &&
            (query.isEmpty || ex.name.localizedCaseInsensitiveContains(query) ||
             ex.primary.contains { $0.name.localizedCaseInsensitiveContains(query) })
        }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if !store.gym.isEmpty {
                            Button { onlyMyGym.toggle() } label: { Chip(text: "Nur mein Gym", filled: onlyMyGym) }
                        }
                        Button { region = nil } label: { Chip(text: "Alle", filled: region == nil) }
                        ForEach(MuscleRegion.allCases) { r in
                            Button { region = region == r ? nil : r } label: { Chip(text: r.name, filled: region == r) }
                        }
                    }
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 16))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Equipment.allCases) { e in
                            Button { equipment = equipment == e ? nil : e } label: { Chip(text: e.name, filled: equipment == e) }
                        }
                    }
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
            .listRowSeparator(.hidden)

            Section {
                ForEach(filtered) { ex in
                    HStack {
                        Button {
                            if selectionMode {
                                if let i = selected.firstIndex(of: ex.id) { selected.remove(at: i) } else { selected.append(ex.id) }
                            } else { info = ex }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ex.name).font(.app(16, .bold))
                                    Text("\(ex.primary.map(\.name).joined(separator: ", ")) · \(ex.equipment.name)")
                                        .font(.app(13)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectionMode {
                                    if let n = selected.firstIndex(of: ex.id) {
                                        Text("\(n + 1)").font(.app(14, .bold)).foregroundStyle(Theme.onAccent)
                                            .frame(width: 28, height: 28).background(Theme.accent, in: Circle())
                                    } else {
                                        Circle().stroke(Color.secondary.opacity(0.4), lineWidth: 1.5).frame(width: 28, height: 28)
                                    }
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if selectionMode {
                            Button { info = ex } label: { Image(systemName: "info.circle").foregroundStyle(.secondary) }
                                .buttonStyle(.plain)
                        }
                    }
                    .swipeActions {
                        if ex.isCustom {
                            Button(role: .destructive) { store.customExercises.removeAll { $0.id == ex.id } } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                }
            } header: {
                Text("\(filtered.count) Übungen").font(.app(13, .bold))
            }
        }
        .searchable(text: $query, prompt: "Übung oder Muskel suchen")
        .navigationTitle(selectionMode ? "Übungen wählen" : "Übungen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(selectionMode ? "Abbrechen" : "Fertig") { dismiss() } }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { creating = true } label: { Label("Eigene Übung erstellen", systemImage: "plus") }
                } label: { Image(systemName: "plus") }
            }
            if selectionMode {
                ToolbarItem(placement: .bottomBar) {
                    Button("\(selected.count) hinzufügen") { onDone(selected); dismiss() }
                        .buttonStyle(AccentButtonStyle())
                        .disabled(selected.isEmpty)
                }
            }
        }
        .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
        .sheet(isPresented: $creating) {
            CustomExerciseView { ex in
                store.customExercises.append(ex)
                if selectionMode { selected.append(ex.id) }
            }
        }
    }
}

struct CustomExerciseView: View {
    @Environment(\.dismiss) private var dismiss
    var onSave: (Exercise) -> Void
    @State private var name = ""
    @State private var primary: Muscle = .brust
    @State private var secondary: Set<Muscle> = []
    @State private var equipment: Equipment = .maschine
    @State private var compound = true

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name der Übung", text: $name).font(.app(17, .bold))
                Picker("Hauptmuskel", selection: $primary) {
                    ForEach(Muscle.allCases) { Text($0.name).tag($0) }
                }
                Picker("Gerät", selection: $equipment) {
                    ForEach(Equipment.allCases) { Text($0.name).tag($0) }
                }
                Toggle("Grundübung (mehrere Gelenke)", isOn: $compound)
                Section("Unterstützende Muskeln") {
                    ForEach(Muscle.allCases.filter { $0 != primary }) { m in
                        Button {
                            if secondary.contains(m) { secondary.remove(m) } else { secondary.insert(m) }
                        } label: {
                            HStack { Text(m.name); Spacer(); if secondary.contains(m) { Image(systemName: "checkmark") } }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
            .font(.app(16))
            .navigationTitle("Eigene Übung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        let ex = Exercise(id: "custom-" + UUID().uuidString.prefix(8).lowercased(), name: name,
                                          primary: [primary], secondary: Array(secondary), equipment: equipment,
                                          mechanic: compound ? .compound : .isolation, isCustom: true)
                        onSave(ex); dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
