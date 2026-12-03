import SwiftUI

struct PlansView: View {
    @EnvironmentObject var store: AppStore
    @State private var editing: WorkoutPlan?
    @State private var showLibrary = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HeadlineText(text: "Training", size: 36)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
                }
                Section {
                    ForEach(store.plans) { plan in
                        NavigationLink { PlanDetailView(planId: plan.id) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(plan.name).font(.app(19, .bold))
                                Text(plan.exercises.compactMap { store.exercise($0.exerciseId)?.name }.prefix(3).joined(separator: " · "))
                                    .font(.app(13)).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .padding(.vertical, 6)
                        }
                    }
                    .onDelete { store.plans.remove(atOffsets: $0) }
                    .onMove { store.plans.move(fromOffsets: $0, toOffset: $1) }

                    Button {
                        editing = WorkoutPlan(name: "")
                    } label: {
                        Label("Neuer Plan", systemImage: "plus").font(.app(16, .bold))
                    }
                } header: { Text("Meine Pläne").font(.app(13, .bold)) }

                Section {
                    Button { showLibrary = true } label: {
                        Label("Alle \(store.allExercises.count) Übungen ansehen", systemImage: "list.bullet").font(.app(16))
                    }
                } header: { Text("Übungen").font(.app(13, .bold)) }
            }
            .toolbar { EditButton() }
            .sheet(item: $editing) { plan in
                PlanEditorView(plan: plan) { saved in
                    if let i = store.plans.firstIndex(where: { $0.id == saved.id }) { store.plans[i] = saved }
                    else { store.plans.append(saved) }
                }
            }
            .sheet(isPresented: $showLibrary) {
                NavigationStack { ExercisePickerView(selectionMode: false) { _ in } }
            }
        }
    }
}

struct PlanDetailView: View {
    @EnvironmentObject var store: AppStore
    let planId: UUID
    @State private var editing: WorkoutPlan?
    @State private var running: WorkoutPlan?
    @State private var info: Exercise?

    private var plan: WorkoutPlan? { store.plans.first { $0.id == planId } }

    var body: some View {
        Group {
            if let plan {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HeadlineText(text: plan.name, size: 36)
                        Text("\(plan.exercises.count) Übungen · \(plan.exercises.reduce(0) { $0 + $1.sets }) Arbeitssätze")
                            .font(.app(15)).foregroundStyle(.secondary)
                        Button("Auf dem Handy starten") { running = plan }
                            .buttonStyle(AccentButtonStyle())
                        Text("Auf der Uhr: FORGE öffnen → Plan antippen.")
                            .font(.app(13)).foregroundStyle(.secondary)

                        ForEach(Array(plan.exercises.enumerated()), id: \.element.id) { i, pe in
                            let ex = store.exercise(pe.exerciseId)
                            let suggestion = Progression.suggest(planExercise: pe, exercise: ex, lastSets: store.lastSets[pe.exerciseId])
                            Button { info = ex } label: {
                                Card {
                                    HStack(alignment: .top) {
                                        Text("\(i + 1)").font(.app(22, .heavy, italic: true)).foregroundStyle(.secondary).frame(width: 30, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(ex?.name ?? pe.exerciseId).font(.app(17, .bold)).multilineTextAlignment(.leading)
                                            Text("\(pe.warmupSets > 0 ? "\(pe.warmupSets) Aufw. + " : "")\(pe.sets) × \(pe.repMin)–\(pe.repMax) Wdh · Pause \(Fmt.duration(TimeInterval(pe.restSeconds)))")
                                                .font(.app(13)).foregroundStyle(.secondary)
                                            if let s = suggestion {
                                                HStack(spacing: 6) {
                                                    Chip(text: "\(Fmt.weight(s.weight)) kg × \(s.reps)", filled: s.increased)
                                                    if s.increased { Text("Gewicht erhöhen!").font(.app(12, .bold)) }
                                                }
                                            }
                                        }
                                        Spacer()
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                }
                .toolbar {
                    Button("Bearbeiten") { editing = plan }
                }
                .sheet(item: $editing) { p in
                    PlanEditorView(plan: p) { saved in
                        if let i = store.plans.firstIndex(where: { $0.id == saved.id }) { store.plans[i] = saved }
                    }
                }
                .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
                .fullScreenCover(item: $running) { PhoneWorkoutView(plan: $0, custom: store.customExercises, lastSets: store.lastSets) }
            } else {
                EmptyState(icon: "trash", title: "Plan gelöscht", text: "")
            }
        }
    }
}

struct PlanEditorView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var plan: WorkoutPlan
    var onSave: (WorkoutPlan) -> Void
    @State private var picking = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Name, z. B. Push", text: $plan.name).font(.app(18, .bold))
                }
                Section {
                    ForEach($plan.exercises) { $pe in
                        PlanExerciseEditor(pe: $pe, exercise: store.exercise(pe.exerciseId))
                    }
                    .onDelete { plan.exercises.remove(atOffsets: $0) }
                    .onMove { plan.exercises.move(fromOffsets: $0, toOffset: $1) }
                    Button { picking = true } label: { Label("Übungen hinzufügen", systemImage: "plus").font(.app(16, .bold)) }
                } header: {
                    HStack {
                        Text("Übungen").font(.app(13, .bold))
                        Spacer()
                        if plan.exercises.count > 1 {
                            Button("Sinnvoll sortieren") {
                                withAnimation { plan.exercises = Progression.sortSensibly(plan.exercises, custom: store.customExercises) }
                            }
                            .font(.app(13, .bold))
                            .textCase(nil)
                        }
                    }
                } footer: {
                    Text("„Sinnvoll sortieren“: Grundübungen vor Isolationsübungen, grosse vor kleinen Muskeln, Bauch am Schluss. Ziehen zum Umsortieren: oben „Bearbeiten“.")
                        .font(.app(12))
                }
            }
            .navigationTitle(plan.name.isEmpty ? "Neuer Plan" : plan.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if plan.name.trimmingCharacters(in: .whitespaces).isEmpty { plan.name = "Mein Plan" }
                        onSave(plan); dismiss()
                    }.bold()
                }
                ToolbarItem(placement: .bottomBar) { EditButton() }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise?.name ?? pe.exerciseId).font(.app(16, .bold))
                        Text("\(pe.sets) × \(pe.repMin)–\(pe.repMax) · \(Fmt.duration(TimeInterval(pe.restSeconds))) Pause")
                            .font(.app(13)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if expanded {
                Stepper("Arbeitssätze: \(pe.sets)", value: $pe.sets, in: 1...10)
                Stepper("Aufwärmsätze: \(pe.warmupSets)", value: $pe.warmupSets, in: 0...4)
                Stepper("Wdh. min: \(pe.repMin)", value: $pe.repMin, in: 1...50)
                    .onChange(of: pe.repMin) { _, v in if pe.repMax < v { pe.repMax = v } }
                Stepper("Wdh. max: \(pe.repMax)", value: $pe.repMax, in: 1...60)
                    .onChange(of: pe.repMax) { _, v in if pe.repMin > v { pe.repMin = v } }
                Stepper("Pause: \(Fmt.duration(TimeInterval(pe.restSeconds)))", value: $pe.restSeconds, in: 15...600, step: 15)
                Stepper("Gewichtssprung: \(Fmt.weight(pe.increment ?? exercise?.equipment.defaultIncrement ?? 2.5)) kg",
                        value: Binding(get: { pe.increment ?? exercise?.equipment.defaultIncrement ?? 2.5 },
                                       set: { pe.increment = $0 }),
                        in: 0.5...20, step: 0.5)
                TextField("Notiz (z. B. Sitzhöhe 4)", text: $pe.note)
            }
        }
        .font(.app(15))
        .padding(.vertical, 4)
    }
}
