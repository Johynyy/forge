import SwiftUI

struct PlansView: View {
    @EnvironmentObject private var store: AppStore
    @State private var editing: WorkoutPlan?
    @State private var showLibrary = false
    @State private var deleting: WorkoutPlan?

    var body: some View {
        NavigationStack {
            Page(title: "Training", subtitle: "\(store.plans.count) Pläne, immer der Reihe nach") {
                ForEach(Array(store.plans.enumerated()), id: \.element.id) { i, plan in
                    HStack(spacing: 0) {
                        NavigationLink { PlanDetailView(planId: plan.id) } label: { row(plan) }
                            .buttonStyle(RowButtonStyle())
                        Menu { menu(plan, i) } label: {
                            Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.secondary)
                                .frame(width: 48, height: 72).contentShape(Rectangle())
                        }
                        .accessibilityLabel("\(plan.name) bearbeiten")
                    }
                    .surface()
                    .contextMenu { menu(plan, i) }
                }
                Button { editing = WorkoutPlan(name: "") } label: { Label("Neuer Plan", systemImage: "plus") }
                    .buttonStyle(SecondaryButtonStyle())

                TrainingDaysCard().padding(.top, 8)

                Button { showLibrary = true } label: {
                    Card(spacing: 4) {
                        CardTitle(text: "Übungsbibliothek", chevron: true)
                        Text("\(store.allExercises.count) Übungen, nach Muskel und Gerät gefiltert").font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                }
                .buttonStyle(RowButtonStyle())
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { plan in PlanEditorView(plan: plan, onSave: save) }
            .sheet(isPresented: $showLibrary) {
                NavigationStack { ExercisePickerView(selectionMode: false) { _ in } }
            }
            .confirmationDialog("„\(deleting?.name ?? "")“ löschen?", isPresented: Binding(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { plan in
                Button("Löschen", role: .destructive) { withAnimation { store.plans.removeAll { $0.id == plan.id } } }
            } message: { _ in
                Text("Deine bisherigen Trainings und Gewichte bleiben erhalten.")
            }
            .navigationDestination(isPresented: $demoDetail) {
                if let first = store.plans.first { PlanDetailView(planId: first.id) }
            }
            .onAppear {
                if DemoData.wants("demoPlan") { demoDetail = true }
                if DemoData.wants("demoEditor") { editing = store.plans.first }
                if DemoData.wants("demoLibrary") { showLibrary = true }
                if DemoData.wants("demoInfo") { demoInfo = store.exercise("latziehen-breit") }
            }
            .sheet(item: $demoInfo) { ExerciseInfoView(exercise: $0) }
        }
    }

    @State private var demoDetail = false
    @State private var demoInfo: Exercise?

    private func save(_ plan: WorkoutPlan) {
        if let i = store.plans.firstIndex(where: { $0.id == plan.id }) { store.plans[i] = plan } else { store.plans.append(plan) }
    }

    @ViewBuilder private func menu(_ plan: WorkoutPlan, _ i: Int) -> some View {
        Button { editing = plan } label: { Label("Bearbeiten", systemImage: "pencil") }
        Button {
            var copy = plan
            copy.id = UUID()
            copy.name += " (Kopie)"
            copy.exercises = copy.exercises.map { var e = $0; e.id = UUID(); return e }
            withAnimation { store.plans.insert(copy, at: i + 1) }
        } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
        if i > 0 {
            Button { withAnimation { store.plans.swapAt(i, i - 1) } } label: { Label("Nach oben", systemImage: "arrow.up") }
        }
        if i < store.plans.count - 1 {
            Button { withAnimation { store.plans.swapAt(i, i + 1) } } label: { Label("Nach unten", systemImage: "arrow.down") }
        }
        Button(role: .destructive) { deleting = plan } label: { Label("Löschen", systemImage: "trash") }
    }

    private func row(_ plan: WorkoutPlan) -> some View {
        let next = store.nextPlan?.id == plan.id
        return HStack(spacing: 14) {
            PlanBadge(letter: plan.letter, size: 56, filled: next)
            VStack(alignment: .leading, spacing: 3) {
                Text(plan.name).font(.app(18, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(plan.exercises.count) Übungen · \(plan.setCount) Sätze · ca. \(plan.estimatedMinutes) Min.")
                    .font(.app(14)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
                if next { Text("Als Nächstes").font(.app(14, .semibold)).foregroundStyle(Theme.accentText) }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 14).padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

// MARK: - Plan ansehen

struct PlanDetailView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var nav: Navigator
    let planId: UUID
    @State private var editing: WorkoutPlan?
    @State private var reordering: WorkoutPlan?
    @State private var info: Exercise?

    private var plan: WorkoutPlan? { store.plans.first { $0.id == planId } }

    var body: some View {
        if let plan {
            Page(title: plan.name, subtitle: "\(plan.setCount) Sätze · \(plan.durationText ?? "ca. \(plan.estimatedMinutes) Min.")") {
                if let text = plan.info { Notice(icon: "lightbulb", title: "Zum Plan", text: text) }
                Card(padding: 6, spacing: 0) {
                    ForEach(Array(plan.exercises.enumerated()), id: \.element.id) { i, pe in
                        if i > 0 { Divider().overlay(Theme.line).padding(.leading, 86) }
                        Button { info = store.exercise(pe.exerciseId) } label: { row(plan, i, pe) }
                            .buttonStyle(RowButtonStyle())
                    }
                }
                Button { reordering = plan } label: { Label("Reihenfolge ändern", systemImage: "arrow.up.arrow.down") }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .safeAreaInset(edge: .bottom) {
                Button { nav.start(plan, store: store) } label: { Label("\(plan.name) starten", systemImage: "play.fill") }
                    .buttonStyle(PrimaryButtonStyle(height: 60))
                    .padding(.horizontal, Space.page).padding(.vertical, 8)
                    .background(Theme.background.opacity(0.94))
                    .disabled(plan.exercises.isEmpty)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .primaryAction) { Button("Bearbeiten") { editing = plan } } }
            .sheet(item: $editing) { p in PlanEditorView(plan: p, onSave: replace) }
            .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
            .sheet(item: $reordering) { p in
                ReorderExercisesView(exercises: p.exercises) { new in
                    var changed = p
                    changed.exercises = new
                    replace(changed)
                }
            }
        } else {
            EmptyState(icon: "trash", title: "Plan gelöscht", text: "Geh zurück und wähle einen anderen.")
        }
    }

    private func replace(_ plan: WorkoutPlan) {
        if let i = store.plans.firstIndex(where: { $0.id == plan.id }) { store.plans[i] = plan }
    }

    private func row(_ plan: WorkoutPlan, _ i: Int, _ pe: PlanExercise) -> some View {
        let suggestion = store.suggestion(for: pe)
        let stalled = suggestion?.increased != true && store.plateauExercises.contains(pe.exerciseId)
        return HStack(alignment: .top, spacing: 14) {
            ExerciseThumb(exerciseId: pe.exerciseId, size: 62)
            VStack(alignment: .leading, spacing: 3) {
                Text(store.exerciseName(pe.exerciseId)).font(.app(16, .semibold)).multilineTextAlignment(.leading)
                Text("\(pe.warmupSets > 0 ? "\(pe.warmupSets) Aufwärmen + " : "")\(pe.sets) × \(pe.repText) · \(pe.supersetWithNext == true ? "ohne Pause weiter" : "Pause \(pe.restText)")")
                    .font(.app(14)).foregroundStyle(Theme.secondary).multilineTextAlignment(.leading)
                if plan.isInSuperset(i) { mark("arrow.triangle.2.circlepath", "Supersatz") }
                if !pe.note.isEmpty { mark("pin.fill", pe.note) }
                if stalled { mark("chart.line.flattrend.xyaxis", "Seit 3 Trainings gleich", Theme.warning) }
                if let s = suggestion {
                    HStack(spacing: 6) {
                        if s.increased { Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold)) }
                        Text("\(s.increased ? "Mehr Gewicht: " : "Ziel: ")\(Fmt.set(s.weight, s.reps))").font(.app(14, .semibold)).monospacedDigit()
                    }
                    .foregroundStyle(s.increased ? Theme.accentText : .primary)
                }
            }
            Spacer(minLength: 0)
            Chevron().padding(.top, 4)
        }
        .padding(10)
        .contentShape(Rectangle())
    }

    private func mark(_ icon: String, _ text: String, _ color: Color = Theme.secondary) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            Text(text).font(.app(14))
        }
        .foregroundStyle(color)
    }
}
