import SwiftUI

struct ExercisePickerView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let selectionMode: Bool
    var onDone: ([String]) -> Void

    @State private var query = ""
    @State private var region: MuscleRegion?
    @State private var equipment: Equipment?
    @State private var selected: [String] = []
    @State private var info: Exercise?
    @State private var creating = false

    private var filtered: [Exercise] {
        store.allExercises.filter { ex in
            (region == nil || ex.primary.contains { $0.region == region }) &&
            (equipment == nil || ex.equipment == equipment) &&
            (query.isEmpty || ex.name.localizedCaseInsensitiveContains(query) ||
             ex.primary.contains { $0.name.localizedCaseInsensitiveContains(query) })
        }
    }

    var body: some View {
        List {
            Section {
                filterRow(MuscleRegion.allCases.map { ($0, $0.name) }, $region)
                filterRow(Equipment.allCases.map { ($0, $0.name) }, $equipment)
            }
            .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            Section {
                ForEach(filtered) { ex in row(ex) }
                    .listRowBackground(Theme.surface)
                if filtered.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Nichts gefunden",
                               text: "Ändere den Filter oder erstelle oben mit + eine eigene Übung.")
                        .listRowBackground(Color.clear)
                }
            } header: {
                Text("\(filtered.count) Übungen").font(.app(14)).foregroundStyle(Theme.secondary).textCase(nil)
            }
        }
        .screenBackground()
        .searchable(text: $query, prompt: "Übung oder Muskel suchen")
        .navigationTitle(selectionMode ? "Übungen wählen" : "Übungen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(selectionMode ? "Abbrechen" : "Fertig") { dismiss() } }
            ToolbarItem(placement: .primaryAction) {
                Button { creating = true } label: { Image(systemName: "plus") }.accessibilityLabel("Eigene Übung erstellen")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selectionMode {
                Button(selected.isEmpty ? "Übungen antippen" : "\(selected.count) hinzufügen") { onDone(selected); dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(selected.isEmpty)
                    .padding(.horizontal, Space.page).padding(.vertical, 8)
                    .background(Theme.background.ignoresSafeArea(edges: .bottom))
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

    /// Reihe zum Filtern. Nochmals antippen hebt den Filter auf.
    private func filterRow<Value: Hashable>(_ options: [(value: Value, name: String)], _ selection: Binding<Value?>) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.value) { option in
                    let on = selection.wrappedValue == option.value
                    Button { selection.wrappedValue = on ? nil : option.value } label: { Chip(text: option.name, filled: on) }
                        .buttonStyle(RowButtonStyle())
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func row(_ ex: Exercise) -> some View {
        HStack(spacing: 12) {
            Button {
                guard selectionMode else { info = ex; return }
                if let i = selected.firstIndex(of: ex.id) { selected.remove(at: i) } else { selected.append(ex.id) }
            } label: {
                HStack(spacing: 12) {
                    ExerciseThumb(exerciseId: ex.id, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ex.name).font(.app(16, .semibold)).multilineTextAlignment(.leading)
                        Text("\(ex.primary.map(\.name).joined(separator: ", ")) · \(ex.equipment.name)")
                            .font(.app(14)).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if selectionMode { check(ex) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if selectionMode {
                Button { info = ex } label: {
                    Image(systemName: "info.circle").font(.system(size: 18)).foregroundStyle(Theme.secondary).frame(width: 36, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Info zu \(ex.name)")
            }
        }
        .swipeActions {
            if ex.isCustom {
                Button(role: .destructive) { store.customExercises.removeAll { $0.id == ex.id } } label: { Label("Löschen", systemImage: "trash") }
            }
        }
    }

    @ViewBuilder private func check(_ ex: Exercise) -> some View {
        if let n = selected.firstIndex(of: ex.id) {
            Text("\(n + 1)").font(.app(15, .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 30, height: 30).background(Theme.accent, in: Circle())
        } else {
            Circle().stroke(Theme.track, lineWidth: 2).frame(width: 30, height: 30)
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
                TextField("Name der Übung", text: $name).font(.app(17, .semibold))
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
            .screenBackground()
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
