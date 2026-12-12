import SwiftUI

struct PlansView: View {
    @EnvironmentObject var store: AppStore
    @State private var editing: WorkoutPlan?
    @State private var showLibrary = false
    @State private var deleting: WorkoutPlan?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HeadlineText(text: "Training", size: 36)
                        .padding(.top, 8)
                    Text("\(store.plans.count) Pläne · Reihenfolge = Trainingsreihenfolge")
                        .font(.app(14)).foregroundStyle(.secondary)

                    ForEach(Array(store.plans.enumerated()), id: \.element.id) { i, plan in
                        NavigationLink { PlanDetailView(planId: plan.id) } label: {
                            planRow(plan, index: i)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { editing = plan } label: { Label("Bearbeiten", systemImage: "pencil") }
                            Button {
                                var copy = plan
                                copy.id = UUID()
                                copy.name += " (Kopie)"
                                copy.exercises = copy.exercises.map { var e = $0; e.id = UUID(); return e }
                                store.plans.insert(copy, at: i + 1)
                            } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
                            if i > 0 {
                                Button { store.plans.swapAt(i, i - 1) } label: { Label("Nach oben", systemImage: "arrow.up") }
                            }
                            if i < store.plans.count - 1 {
                                Button { store.plans.swapAt(i, i + 1) } label: { Label("Nach unten", systemImage: "arrow.down") }
                            }
                            Button(role: .destructive) { deleting = plan } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                    Text("Tipp: Plan lange drücken zum Bearbeiten, Verschieben oder Löschen.")
                        .font(.app(12)).foregroundStyle(.secondary)

                    TrainingDaysCard()

                    Button { editing = WorkoutPlan(name: "") } label: {
                        Label("Neuer Plan", systemImage: "plus")
                    }
                    .buttonStyle(AccentButtonStyle())
                    .padding(.top, 4)

                    SectionTitle(text: "Mein Gym")
                    NavigationLink { MyGymView() } label: {
                        Card {
                            HStack(spacing: 14) {
                                Image(systemName: "building.2.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Theme.onAccent)
                                    .frame(width: 44, height: 44)
                                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Geräte in meinem Gym").font(.app(17, .bold))
                                    Text("\(store.gym.count) Geräte · Startgewichte · Räume")
                                        .font(.app(13)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    SectionTitle(text: "Übungen")
                    Button { showLibrary = true } label: {
                        Card {
                            HStack(spacing: 14) {
                                Image(systemName: "dumbbell.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Theme.onAccent)
                                    .frame(width: 44, height: 44)
                                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Übungsbibliothek").font(.app(17, .bold))
                                    Text("\(store.allExercises.count) Übungen · nach Muskel & Gerät filtern")
                                        .font(.app(13)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .sheet(item: $editing) { plan in
                PlanEditorView(plan: plan) { saved in
                    if let i = store.plans.firstIndex(where: { $0.id == saved.id }) { store.plans[i] = saved }
                    else { store.plans.append(saved) }
                }
            }
            .sheet(isPresented: $showLibrary) {
                NavigationStack { ExercisePickerView(selectionMode: false) { _ in } }
            }
            .confirmationDialog("Plan „\(deleting?.name ?? "")“ löschen?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    if let d = deleting { store.plans.removeAll { $0.id == d.id } }
                    deleting = nil
                }
            }
        }
    }

    /// „Ganzkörper A“ → „A“, „Push“ → „P“, „Oberkörper 2“ → „2“.
    private func badge(_ name: String) -> String {
        let words = name.split(separator: " ").map(String.init).filter { $0.first?.isLetter == true || $0.first?.isNumber == true }
        if let last = words.last, words.count > 1, last.count <= 2 { return last.uppercased() }
        return String(words.first?.first ?? "•").uppercased()
    }

    private func planRow(_ plan: WorkoutPlan, index i: Int) -> some View {
        let sets = plan.exercises.reduce(0) { $0 + $1.sets }
        let isNext = store.nextPlan?.id == plan.id
        return HStack(spacing: 14) {
            Text(badge(plan.name))
                .font(.app(24, .heavy, italic: true))
                .foregroundStyle(PlanPalette.onColor(i))
                .frame(width: 54, height: 54)
                .background(PlanPalette.color(i), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                if isNext {
                    Text("ALS NÄCHSTES").font(.app(10, .bold)).tracking(0.8)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .foregroundStyle(PlanPalette.onColor(i))
                        .background(PlanPalette.color(i), in: Capsule())
                }
                Text(plan.name).font(.app(18, .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(plan.exercises.count) Übungen · \(sets) Sätze").font(.app(13)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct PlanDetailView: View {
    @EnvironmentObject var store: AppStore
    let planId: UUID
    @State private var editing: WorkoutPlan?
    @State private var running: WorkoutPlan?
    @State private var info: Exercise?
    @State private var reordering: WorkoutPlan?

    private var plan: WorkoutPlan? { store.plans.first { $0.id == planId } }

    var body: some View {
        Group {
            if let plan {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        let ci = store.planIndex(plan.id)
                        VStack(alignment: .leading, spacing: 10) {
                            HeadlineText(text: plan.name, size: 34)
                            Text("\(plan.exercises.count) Übungen · \(plan.exercises.reduce(0) { $0 + $1.sets }) Arbeitssätze")
                                .font(.app(15, .bold)).opacity(0.75)
                            Button { running = plan } label: {
                                Label("Auf dem Handy starten", systemImage: "play.fill")
                                    .font(.app(16, .bold))
                                    .foregroundStyle(PlanPalette.color(ci))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(PlanPalette.onColor(ci), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .foregroundStyle(PlanPalette.onColor(ci))
                        .padding(20)
                        .background(PlanPalette.color(ci), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        HStack {
                            Text("Übung antippen für Ausführung und Muskeln.")
                                .font(.app(13)).foregroundStyle(.secondary)
                            Spacer()
                            Button { reordering = plan } label: {
                                Label("Reihenfolge", systemImage: "arrow.up.arrow.down")
                                    .font(.app(13, .bold))
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .cardStyle(radius: 14)
                            }
                            .buttonStyle(.plain)
                        }

                        let stalled = store.plateauExercises
                        ForEach(Array(plan.exercises.enumerated()), id: \.element.id) { i, pe in
                            let ex = store.exercise(pe.exerciseId)
                            let suggestion = Progression.suggest(planExercise: pe, exercise: ex, lastSets: store.lastSets[pe.exerciseId])
                            Button { info = ex } label: {
                                Card {
                                    HStack(alignment: .top, spacing: 12) {
                                        ZStack(alignment: .bottomTrailing) {
                                            ExerciseThumb(exerciseId: pe.exerciseId, size: 60)
                                            Text("\(i + 1)").font(.app(12, .heavy, italic: true))
                                                .foregroundStyle(.white).frame(width: 22, height: 22)
                                                .background(.black.opacity(0.7), in: Circle()).offset(x: 4, y: 4)
                                        }
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(ex?.name ?? pe.exerciseId).font(.app(17, .bold)).multilineTextAlignment(.leading)
                                            Text("\(pe.warmupSets > 0 ? "\(pe.warmupSets) Aufw. + " : "")\(pe.sets) × \(pe.repMin)–\(pe.repMax) Wdh · \(pe.supersetWithNext == true ? "ohne Pause weiter" : "Pause \(Fmt.duration(TimeInterval(pe.restSeconds)))")")
                                                .font(.app(13)).foregroundStyle(.secondary)
                                            if plan.isInSuperset(i) {
                                                Label(pe.supersetWithNext == true ? "Supersatz: danach direkt die nächste Übung" : "Supersatz mit der Übung davor",
                                                      systemImage: "arrow.triangle.2.circlepath")
                                                    .font(.app(12, .bold)).foregroundStyle(PlanPalette.color(store.planIndex(plan.id)))
                                            }
                                            if ExerciseMedia.hasImages(pe.exerciseId) {
                                                Label("Ausführung ansehen", systemImage: "play.circle.fill")
                                                    .font(.app(12, .bold)).foregroundStyle(PlanPalette.color(store.planIndex(plan.id)))
                                            }
                                            if let m = store.machine(pe.machineId) {
                                                Label(m.title + (m.startWeight.map { " · Start \(Fmt.weight($0)) kg" } ?? ""), systemImage: "mappin.and.ellipse")
                                                    .font(.app(12, .bold)).foregroundStyle(.secondary)
                                            } else if !store.gym.isEmpty && store.machines(for: pe.exerciseId).isEmpty {
                                                Label("Gerät nicht in „Mein Gym“", systemImage: "questionmark.circle")
                                                    .font(.app(12, .bold)).foregroundStyle(Theme.carbs)
                                            }
                                            if !pe.note.isEmpty {
                                                Label(pe.note, systemImage: "pin.fill").font(.app(12, .bold)).foregroundStyle(.secondary)
                                            }
                                            if stalled.contains(pe.exerciseId) && suggestion?.increased != true {
                                                Label("Stillstand seit 3 Trainings", systemImage: "chart.line.flattrend.xyaxis")
                                                    .font(.app(12, .bold)).foregroundStyle(Theme.carbs)
                                            }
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
                .screenBackground()
                .toolbar {
                    Button("Bearbeiten") { editing = plan }
                }
                .sheet(item: $editing) { p in
                    PlanEditorView(plan: p) { saved in
                        if let i = store.plans.firstIndex(where: { $0.id == saved.id }) { store.plans[i] = saved }
                    }
                }
                .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
                .sheet(item: $reordering) { p in
                    ReorderExercisesView(exercises: p.exercises, color: PlanPalette.color(store.planIndex(p.id))) { new in
                        if let i = store.plans.firstIndex(where: { $0.id == p.id }) { store.plans[i].exercises = new }
                    }
                }
                .fullScreenCover(item: $running) {
                    PhoneWorkoutView(plan: $0, custom: store.customExercises, lastSets: store.lastSets, feelings: store.lastFeelings,
                                     plateaus: store.plateauExercises, deload: store.isDeloadActive, machines: store.gym)
                }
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
    @EnvironmentObject var store: AppStore
    @Binding var pe: PlanExercise
    let exercise: Exercise?
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise?.name ?? pe.exerciseId).font(.app(16, .bold))
                        Text("\(pe.sets) × \(pe.repMin)–\(pe.repMax) · \(pe.supersetWithNext == true ? "Supersatz → nächste Übung" : "\(Fmt.duration(TimeInterval(pe.restSeconds))) Pause")")
                            .font(.app(13)).foregroundStyle(pe.supersetWithNext == true ? Theme.accent : .secondary)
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
                let options = store.machines(for: pe.exerciseId)
                Picker("Gerät", selection: Binding(get: { pe.machineId ?? "" }, set: { pe.machineId = $0.isEmpty ? nil : $0 })) {
                    Text("Keins gewählt").tag("")
                    ForEach(options) { m in
                        Text(m.title + (m.startWeight.map { " · Start \(Fmt.weight($0)) kg" } ?? "")).tag(m.id)
                    }
                    if let id = pe.machineId, !options.contains(where: { $0.id == id }), let m = store.machine(id) {
                        Text(m.title).tag(m.id)
                    }
                }
                Toggle("Supersatz mit nächster Übung", isOn: Binding(get: { pe.supersetWithNext == true },
                                                                      set: { pe.supersetWithNext = $0 ? true : nil }))
                    .tint(Theme.accent)
                TextField("Notiz (z. B. Sitzhöhe 4)", text: $pe.note)
            }
        }
        .font(.app(15))
        .padding(.vertical, 4)
    }
}


/// Reihenfolge der Übungen ändern: an den Griffen rechts ziehen.
/// Ein Supersatz bleibt zusammen und wird als ein Block verschoben.
struct ReorderExercisesView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var blocks: [[PlanExercise]]
    let color: Color
    var onSave: ([PlanExercise]) -> Void

    init(exercises: [PlanExercise], color: Color, onSave: @escaping ([PlanExercise]) -> Void) {
        var result: [[PlanExercise]] = []
        var current: [PlanExercise] = []
        for pe in exercises {
            current.append(pe)
            if pe.supersetWithNext != true { result.append(current); current = [] }
        }
        if !current.isEmpty { result.append(current) }
        _blocks = State(initialValue: result)
        self.color = color
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(blocks, id: \.self) { block in
                        VStack(alignment: .leading, spacing: 8) {
                            if block.count > 1 {
                                Label("SUPERSATZ", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.app(11, .bold)).foregroundStyle(color)
                            }
                            ForEach(block) { pe in
                                HStack(spacing: 12) {
                                    ExerciseThumb(exerciseId: pe.exerciseId, size: 40)
                                    Text(store.exercise(pe.exerciseId)?.name ?? pe.exerciseId)
                                        .font(.app(15, .bold)).lineLimit(2)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onMove { blocks.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Rechts an den drei Strichen ziehen. Beim nächsten Training gilt die neue Reihenfolge.")
                        .font(.app(12))
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reihenfolge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        var flat: [PlanExercise] = []
                        for block in blocks {
                            for k in block.indices {
                                var pe = block[k]
                                pe.supersetWithNext = k < block.count - 1 ? true : nil
                                flat.append(pe)
                            }
                        }
                        onSave(flat)
                        dismiss()
                    }.bold()
                }
            }
        }
    }
}
