import SwiftUI

struct PlanEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var plan: WorkoutPlan
    let onSave: (WorkoutPlan) -> Void
    @State private var picking = false
    @State private var editMode: EditMode = .inactive

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Name, zum Beispiel Push", text: $plan.name).font(.app(18, .semibold))
                }
                .listRowBackground(Theme.surface)
                Section {
                    ForEach($plan.exercises) { $pe in
                        PlanExerciseEditor(pe: $pe, exercise: store.exercise(pe.exerciseId))
                    }
                    .onDelete { plan.exercises.remove(atOffsets: $0) }
                    .onMove { plan.exercises.move(fromOffsets: $0, toOffset: $1) }
                    Button { picking = true } label: {
                        Label("Übungen hinzufügen", systemImage: "plus").font(.app(16, .semibold)).foregroundStyle(Theme.accentText)
                            .frame(minHeight: 44)
                    }
                } header: {
                    Text("Übungen").font(.app(15, .semibold)).foregroundStyle(Theme.secondary).textCase(nil)
                }
                .listRowBackground(Theme.surface)
                if plan.exercises.count > 1 {
                    Section {
                        Button(editMode == .active ? "Fertig mit Sortieren" : "Selbst sortieren oder löschen") {
                            withAnimation { editMode = editMode == .active ? .inactive : .active }
                        }
                        Button("Sinnvoll sortieren") {
                            withAnimation { plan.exercises = Progression.sortSensibly(plan.exercises, custom: store.customExercises) }
                        }
                    } footer: {
                        Text("„Sinnvoll sortieren“ setzt Grundübungen vor Isolationsübungen, grosse vor kleine Muskeln und Bauch ans Ende.")
                            .font(.app(13))
                    }
                    .font(.app(16)).foregroundStyle(Theme.accentText)
                    .listRowBackground(Theme.surface)
                }
            }
            .environment(\.editMode, $editMode)
            .screenBackground()
            .navigationTitle(plan.name.isEmpty ? "Neuer Plan" : plan.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if plan.name.trimmingCharacters(in: .whitespaces).isEmpty { plan.name = "Mein Plan" }
                        onSave(plan)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $picking) {
                NavigationStack {
                    ExercisePickerView(selectionMode: true) { ids in
                        plan.exercises += ids.map { PlanExercise(exerciseId: $0, restSeconds: store.settings.defaultRest) }
                    }
                }
            }
        }
    }
}

struct PlanExerciseEditor: View {
    @Binding var pe: PlanExercise
    let exercise: Exercise?
    @State private var expanded = false

    private var increment: Double { pe.increment ?? exercise?.equipment.defaultIncrement ?? 2.5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    ExerciseThumb(exerciseId: pe.exerciseId, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise?.name ?? pe.exerciseId).font(.app(16, .semibold)).multilineTextAlignment(.leading)
                        Text("\(pe.sets) × \(pe.repText) · \(pe.supersetWithNext == true ? "Supersatz" : pe.restText)")
                            .font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.secondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Stepper("Arbeitssätze: \(pe.sets)", value: $pe.sets, in: 1...10)
                Stepper("Aufwärmsätze: \(pe.warmupSets)", value: $pe.warmupSets, in: 0...4)
                Stepper("Wiederholungen ab: \(pe.repMin)", value: $pe.repMin, in: 1...50)
                    .onChange(of: pe.repMin) { _, v in if pe.repMax < v { pe.repMax = v } }
                Stepper("Wiederholungen bis: \(pe.repMax)", value: $pe.repMax, in: 1...60)
                    .onChange(of: pe.repMax) { _, v in if pe.repMin > v { pe.repMin = v } }
                Stepper("Pause: \(pe.restText)", value: Binding(get: { pe.restSeconds }, set: { new in
                    // Der Abstand eines Bereichs (z. B. 90–120 s) bleibt gleich.
                    if let low = pe.restMin { pe.restMin = max(15, low + new - pe.restSeconds) }
                    pe.restSeconds = new
                }), in: 15...600, step: 15)
                Stepper("Gewichtssprung: \(Fmt.weight(increment)) kg",
                        value: Binding(get: { increment }, set: { pe.increment = $0 }), in: 0.5...20, step: 0.5)
                Toggle("Einarmig (Wdh. pro Seite)", isOn: Binding(get: { pe.perSide == true }, set: { pe.perSide = $0 ? true : nil }))
                Toggle("Supersatz mit nächster Übung", isOn: Binding(get: { pe.supersetWithNext == true },
                                                                      set: { pe.supersetWithNext = $0 ? true : nil }))
                TextField("Notiz, zum Beispiel Sitzhöhe 4", text: $pe.note)
                    .padding(12).control()
            }
        }
        .font(.app(15))
        .padding(.vertical, 4)
    }
}

/// Reihenfolge der Übungen ändern. Ein Supersatz bleibt zusammen und wird als ein Block verschoben.
struct ReorderExercisesView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var blocks: [[PlanExercise]]
    let onSave: ([PlanExercise]) -> Void

    init(exercises: [PlanExercise], onSave: @escaping ([PlanExercise]) -> Void) {
        var result: [[PlanExercise]] = []
        var current: [PlanExercise] = []
        for pe in exercises {
            current.append(pe)
            if pe.supersetWithNext != true { result.append(current); current = [] }
        }
        if !current.isEmpty { result.append(current) }
        _blocks = State(initialValue: result)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(blocks, id: \.self) { block in
                        VStack(alignment: .leading, spacing: 8) {
                            if block.count > 1 { Text("Supersatz").font(.app(13, .semibold)).foregroundStyle(Theme.accentText) }
                            ForEach(block) { pe in
                                HStack(spacing: 12) {
                                    ExerciseThumb(exerciseId: pe.exerciseId, size: 44)
                                    Text(store.exerciseName(pe.exerciseId)).font(.app(16, .medium)).lineLimit(2)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onMove { blocks.move(fromOffsets: $0, toOffset: $1) }
                    .listRowBackground(Theme.surface)
                } footer: {
                    Text("Rechts an den drei Strichen ziehen. Gilt ab dem nächsten Training.").font(.app(13))
                }
            }
            .environment(\.editMode, .constant(.active))
            .screenBackground()
            .navigationTitle("Reihenfolge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(blocks.flatMap { block in
                            block.indices.map { k in
                                var pe = block[k]
                                pe.supersetWithNext = k < block.count - 1 ? true : nil
                                return pe
                            }
                        })
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
