import Combine
import SwiftUI

/// Training auf dem iPhone. Oben: was du machst (Bild, Ziel, Notiz). Unten in Daumenhöhe: alles, was du drückst.
struct WorkoutView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model: WorkoutSessionModel
    @State private var showCheckIn: Bool
    @State private var showOverview = false
    @State private var confirmEnd = false
    @State private var info: Exercise?
    @State private var finished: WorkoutLog?
    @State private var editingNote: Int?
    @State private var noteText = ""

    init(session: Navigator.Session) {
        _model = StateObject(wrappedValue: session.model)
        _showCheckIn = State(initialValue: session.checkIn)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let finished {
                WorkoutSummaryView(log: finished) { dismiss() }
                    .transition(.opacity)
            } else if showCheckIn {
                CheckInView(planName: model.planName) { easy, readiness in
                    // In der lockeren Woche ist alles schon leichter, nicht doppelt reduzieren.
                    if !model.isDeload {
                        if easy { model.applyEasyDay() } else { model.readiness = readiness }
                    }
                    withAnimation(.easeInOut(duration: 0.25)) { showCheckIn = false }
                    keep()
                } onCancel: { dismiss() }
                .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    header
                    ScrollView {
                        if model.exercises.indices.contains(model.currentExercise) {
                            exercisePage(model.currentExercise).id(model.exercises[model.currentExercise].id)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    SetPanel(model: model, finish: finish)
                }
                if model.restEnd != nil {
                    RestView(model: model).transition(.opacity).zIndex(1)
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.restEnd != nil)
        .sheet(isPresented: $showOverview) {
            WorkoutOverviewSheet(model: model, onFinish: { showOverview = false; finish() },
                                 onDiscard: { showOverview = false; discard() })
        }
        .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
        .alert("Notiz zum Gerät", isPresented: Binding(get: { editingNote != nil }, set: { if !$0 { editingNote = nil } })) {
            TextField("z. B. Sitzhöhe 4, Griff Mitte", text: $noteText)
            Button("Sichern") { saveNote() }
            Button("Abbrechen", role: .cancel) { editingNote = nil }
        } message: {
            Text("Steht beim nächsten Mal wieder hier.")
        }
        .confirmationDialog("Training beenden?", isPresented: $confirmEnd, titleVisibility: .visible) {
            if model.doneSets > 0 { Button("Speichern und beenden") { finish() } }
            Button("Pausieren und später weitermachen") { keep(); dismiss() }
            Button("Verwerfen", role: .destructive) { discard() }
            Button("Weiter trainieren", role: .cancel) {}
        }
        .onAppear(perform: begin)
        .onDisappear(perform: end)
        .onReceive(model.objectWillChange.debounce(for: .seconds(0.6), scheduler: RunLoop.main)) { _ in keep() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { keep() } }
        .onChange(of: model.restEnd) { _, end in announceRest(end) }
        .sensoryFeedback(.success, trigger: model.doneSets) { old, new in new > old }
    }

    // MARK: Kopf

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                IconButton(icon: "xmark", label: "Training beenden oder pausieren") { confirmEnd = true }
                VStack(spacing: 0) {
                    Text(model.planName).font(.app(16, .semibold)).lineLimit(1)
                    TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                        HStack(spacing: 10) {
                            Text(Fmt.duration(ctx.date.timeIntervalSince(model.start)))
                                .font(.app(14)).monospacedDigit().foregroundStyle(Theme.secondary)
                            LiveHeartBadge(now: ctx.date)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                IconButton(icon: "list.bullet", label: "Übersicht aller Übungen") { showOverview = true }
            }
            HStack(spacing: 4) {
                ForEach(Array(model.exercises.enumerated()), id: \.element.id) { i, ex in
                    ProgressTrack(value: Double(ex.doneCount) / Double(max(ex.sets.count, 1)), height: 5)
                        .overlay {
                            if i == model.currentExercise { Capsule().strokeBorder(Color.primary.opacity(0.7), lineWidth: 1) }
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .onTapGesture { model.jump(toExercise: i) }
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(model.doneSets) von \(model.totalSets) Sätzen geschafft")
        }
        .padding(.horizontal, Space.page)
        .padding(.top, 6)
    }

    // MARK: Übung

    private func exercisePage(_ e: Int) -> some View {
        let ex = model.exercises[e]
        return VStack(alignment: .leading, spacing: Space.gap) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Übung \(e + 1) von \(model.exercises.count)").font(.app(14, .medium)).foregroundStyle(Theme.secondary)
                Text(ex.name).font(.display(32)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("\(ex.repText) Wdh. · \(ex.supersetWithNext == true ? "danach ohne Pause weiter" : "Pause \(ex.restText)")")
                    .font(.app(16)).foregroundStyle(Theme.secondary)
            }
            if ex.lastTime != nil || ex.suggestionNote != nil { lastTimeRow(ex) }
            superset(e)
            if ExerciseMedia.hasImages(ex.exerciseId) { ExerciseAnimationView(exerciseId: ex.exerciseId) }
            if ex.plateau == true { plateau(e) }
            if let cue = ex.cue, !cue.isEmpty { Notice(icon: "eye", title: "Worauf achten", text: cue) }
            noteRow(ex, e)
            HStack(spacing: 8) {
                Button { info = store.exercise(ex.exerciseId) } label: { Label("Muskeln", systemImage: "figure.arms.open") }
                    .buttonStyle(SecondaryButtonStyle())
                if let v = ex.videoURL, let url = URL(string: v) { VideoLink(url: url, source: ex.videoSource) }
            }
            if let next = model.nextExerciseName {
                Text("Danach: \(next)").font(.app(15)).foregroundStyle(Theme.secondary).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.page)
        .padding(.top, 4).padding(.bottom, 20)
    }

    private func lastTimeRow(_ ex: DraftExercise) -> some View {
        HStack(spacing: 10) {
            if let last = ex.lastTime {
                Text("Letztes Mal \(Text(last).fontWeight(.semibold))").font(.app(15)).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let note = ex.suggestionNote {
                let up = note == "Mehr Gewicht"
                Chip(text: note, icon: up ? "arrow.up" : nil, filled: up)
            }
        }
    }

    @ViewBuilder private func superset(_ e: Int) -> some View {
        let partners = model.supersetPartners(of: e)
        if !partners.isEmpty {
            Notice(icon: "arrow.triangle.2.circlepath", title: "Supersatz",
                   text: "Abwechselnd mit \(partners.map(\.name).joined(separator: ", ")). Pause erst, wenn beide gemacht sind.")
        }
    }

    private func plateau(_ e: Int) -> some View {
        Notice(icon: "chart.line.flattrend.xyaxis", title: "Seit 3 Trainings kein Fortschritt",
               text: "Das passiert allen. Bewährter Trick: heute 10 % weniger Gewicht, sauber bis zum oberen Ende der Wiederholungen, dann in 2–3 Wochen wieder hocharbeiten. Prüf auch Schlaf und Essen.",
               tint: Theme.warning) {
            Button("Heute 10 % weniger") { withAnimation { model.resetAfterPlateau(e) } }.buttonStyle(SecondaryButtonStyle())
        }
    }

    private func noteRow(_ ex: DraftExercise, _ e: Int) -> some View {
        Button {
            noteText = ex.note ?? ""
            editingNote = e
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "pin.fill").foregroundStyle(ex.note == nil ? Theme.secondary : Theme.accentText)
                Text(ex.note ?? "Einstellung am Gerät merken").font(.app(16, ex.note == nil ? .regular : .semibold))
                    .foregroundStyle(ex.note == nil ? Theme.secondary : .primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "pencil").foregroundStyle(Theme.secondary)
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 16).frame(minHeight: 52)
            .surface(16)
        }
        .buttonStyle(RowButtonStyle())
    }

    // MARK: Ablauf

    private func begin() {
        UIApplication.shared.isIdleTimerDisabled = true
        health.startLiveHeart(since: model.start)
        DemoData.prepare(model)
        if DemoData.wants("demoOverview") { showOverview = true }
        if DemoData.wants("demoSummary") { finish() }
        if let end = model.restEnd { announceRest(end) }
    }

    private func end() {
        UIApplication.shared.isIdleTimerDisabled = false
        health.stopLiveHeart()
        announceRest(nil)
    }

    /// Stand sichern. Beendet iOS die App mitten im Training, geht nichts verloren.
    private func keep() {
        guard finished == nil, !showCheckIn, !discarded else { return }
        store.keepActiveWorkout(model.snapshot)
    }

    @State private var discarded = false

    private func discard() {
        discarded = true
        store.keepActiveWorkout(nil)
        dismiss()
    }

    private func announceRest(_ end: Date?) {
        guard let end, let ex = model.current, let set = model.currentDraftSet else {
            RestNotification.cancel()
            RestActivityController.end()
            return
        }
        let next = Fmt.set(set.weight, set.reps)
        RestNotification.schedule(at: end, next: "\(ex.name), \(next)")
        RestActivityController.start(end: end, plan: model.planName, nextExercise: ex.name, nextSet: next)
    }

    private func saveNote() {
        if let e = editingNote, model.exercises.indices.contains(e) {
            let t = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
            model.exercises[e].note = t.isEmpty ? nil : t
            store.setNote(t, exerciseId: model.exercises[e].exerciseId)
        }
        editingNote = nil
    }

    private func finish() {
        guard finished == nil else { return }
        let log = model.makeLog(end: model.endDate, avgHR: nil, maxHR: nil, energy: nil, source: "phone")
        model.skipRest()
        if log.exercises.isEmpty { discard(); return }
        withAnimation(.easeInOut(duration: 0.25)) { finished = log }
        store.addLog(log)
        store.keepActiveWorkout(nil)
        store.refreshReminders()
        if store.settings.saveToHealth && !DemoData.isEnabled {
            health.saveWorkout(start: log.start, end: log.end, planName: log.planName, sets: log.workSetCount, volume: log.volume)
        }
        health.stopLiveHeart()
        loadHeart(for: log, retry: true)
    }

    /// Puls und Kalorien aus Apple Health. Die Uhr gleicht manchmal verzögert ab, darum nach 30 Sekunden nochmals.
    private func loadHeart(for log: WorkoutLog, retry: Bool) {
        guard !DemoData.isEnabled else { return }
        health.workoutStats(start: log.start, end: log.end) { avg, max, kcal in
            if avg != nil || kcal != nil {
                store.setHeart(avg: avg, max: max, kcal: kcal, for: log.id)
                if finished?.id == log.id {
                    finished?.avgHeartRate = avg
                    finished?.maxHeartRate = max
                    finished?.activeEnergy = kcal
                }
            }
            if retry { DispatchQueue.main.asyncAfter(deadline: .now() + 30) { loadHeart(for: log, retry: false) } }
        }
    }
}

// MARK: - Bedienfeld

/// Alles in Daumenhöhe: Sätze, Gewicht, Wiederholungen und „Satz fertig“.
struct SetPanel: View {
    @ObservedObject var model: WorkoutSessionModel
    let finish: () -> Void

    var body: some View {
        let e = model.currentExercise
        VStack(spacing: 12) {
            if let ex = model.current {
                setStrip(ex, e)
                if ex.sets.indices.contains(model.currentSet) {
                    let s = model.currentSet
                    HStack(spacing: 10) {
                        ValueControl(label: "Gewicht", unit: "kg", value: ex.sets[s].weight, step: ex.increment, decimals: true) {
                            model.setWeight($0, exercise: e, set: s)
                        }
                        ValueControl(label: ex.perSide == true ? "Wdh. pro Seite" : "Wiederholungen", unit: nil,
                                     value: Double(ex.sets[s].reps), step: 1, decimals: false) {
                            model.setReps(Int($0), exercise: e, set: s)
                        }
                    }
                    .id("\(ex.id)-\(ex.sets[s].id)")
                }
            }
            HStack(spacing: 10) {
                arrow("chevron.left", "Vorherige Übung", enabled: e > 0) { model.jump(toExercise: e - 1) }
                mainButton(e)
                arrow("chevron.right", "Nächste Übung", enabled: e < model.exercises.count - 1) { model.jump(toExercise: e + 1) }
            }
        }
        .padding(.horizontal, Space.page)
        .padding(.top, 12).padding(.bottom, 8)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous)
                .fill(Theme.surface)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 24) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    // MARK: Sätze

    private func setStrip(_ ex: DraftExercise, _ e: Int) -> some View {
        HStack(spacing: 8) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(ex.sets.enumerated()), id: \.element.id) { s, set in
                            setPill(ex, s, set).id(set.id)
                                .contextMenu { setMenu(e, s) }
                        }
                    }
                }
                .onChange(of: model.currentSet) { _, s in
                    if ex.sets.indices.contains(s) { withAnimation { proxy.scrollTo(ex.sets[s].id, anchor: .center) } }
                }
            }
            Menu {
                Button { withAnimation { model.addSet(to: e) } } label: { Label("Satz hinzufügen", systemImage: "plus") }
                Button { withAnimation { model.addSet(to: e, type: .drop) } } label: { Label("Dropsatz hinzufügen", systemImage: "arrow.down.right") }
                Section("Gewählter Satz") { setMenu(e, model.currentSet) }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).foregroundStyle(.primary)
                    .frame(width: 48, height: 48).control()
            }
            .accessibilityLabel("Sätze bearbeiten")
        }
    }

    private func setPill(_ ex: DraftExercise, _ s: Int, _ set: DraftSet) -> some View {
        let current = s == model.currentSet
        let shape = RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
        return Button { model.currentSet = s } label: {
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    if set.done { Image(systemName: "checkmark").font(.system(size: 10, weight: .black)) }
                    Text(name(ex, s)).font(.app(12, .medium))
                    if let r = set.rir { Text("· \(r) übrig").font(.app(12)) }
                }
                .opacity(set.done ? 0.8 : 1)
                Text(set.weight > 0 ? "\(Fmt.weight(set.weight)) × \(set.reps)" : "\(set.reps) Wdh.")
                    .font(.display(17, .bold))
            }
            .foregroundStyle(set.done ? Theme.onAccent : (current ? .primary : Theme.secondary))
            .padding(.horizontal, 14).padding(.vertical, 5).frame(minWidth: 76, minHeight: 48)
            .background(set.done ? Theme.accent : Theme.control, in: shape)
            .overlay { if current { shape.strokeBorder(set.done ? Color.primary : Theme.accentText, lineWidth: 2) } }
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel("\(name(ex, s)), \(Fmt.set(set.weight, set.reps))\(set.done ? ", geschafft" : "")")
    }

    private func name(_ ex: DraftExercise, _ s: Int) -> String {
        switch ex.sets[s].type {
        case .warmup: return "Aufwärmen"
        case .drop: return "Dropsatz"
        case .normal: return "Satz \(ex.sets.prefix(s + 1).filter { $0.type == .normal }.count)"
        }
    }

    @ViewBuilder private func setMenu(_ e: Int, _ s: Int) -> some View {
        if model.exercises.indices.contains(e), model.exercises[e].sets.indices.contains(s) {
            if model.exercises[e].sets[s].done {
                Button { model.uncomplete(exercise: e, set: s) } label: { Label("Als offen markieren", systemImage: "arrow.uturn.backward") }
            }
            Menu {
                ForEach(0..<5) { r in
                    Button(r == 0 ? "Bis zum Versagen" : "Noch \(r) Wdh. möglich") { model.exercises[e].sets[s].rir = r }
                }
            } label: { Label("Wie schwer war es?", systemImage: "gauge.with.dots.needle.50percent") }
            if model.exercises[e].sets.count > 1 {
                Button(role: .destructive) { withAnimation { model.removeSet(exercise: e, set: s) } } label: {
                    Label("Satz löschen", systemImage: "trash")
                }
            }
        }
    }

    // MARK: Knöpfe

    @ViewBuilder private func mainButton(_ e: Int) -> some View {
        if model.isFinished {
            Button { finish() } label: { Label("Training beenden", systemImage: "flag.checkered") }
                .buttonStyle(PrimaryButtonStyle(height: 60))
        } else if let set = model.currentDraftSet, !set.done {
            Button {
                Keyboard.hide()
                model.complete(exercise: e, set: model.currentSet)
            } label: {
                Label(model.supersetNextName.map { "Fertig, weiter: \($0)" } ?? "Satz fertig", systemImage: "checkmark")
            }
            .buttonStyle(PrimaryButtonStyle(height: 60))
        } else {
            Button { model.moveToNextOpen() } label: { Label("Nächster offener Satz", systemImage: "arrow.right") }
                .buttonStyle(PrimaryButtonStyle(height: 60))
        }
    }

    private func arrow(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(.primary)
                .frame(width: 52, height: 60).control(19)
        }
        .buttonStyle(RowButtonStyle())
        .disabled(!enabled).opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }
}

/// Grosse Zahl mit Minus und Plus. Auf die Zahl tippen = direkt eingeben, Knopf halten = schnell ändern.
struct ValueControl: View {
    let label: String
    let unit: String?
    let value: Double
    let step: Double
    let decimals: Bool
    let change: (Double) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField(Fmt.weight(value), text: $text)
                    .keyboardType(decimals ? .decimalPad : .numberPad)
                    .multilineTextAlignment(.center)
                    // Feste Grösse: Mit minimumScaleFactor schrumpft iOS das Feld auf die Hälfte, auch wenn Platz ist.
                    .font(.display(text.count < 6 ? 44 : 34))
                    .focused($focused)
                    .fixedSize(horizontal: text.count < 6, vertical: true)
                    .accessibilityLabel(label)
                if let unit { Text(unit).font(.app(16, .semibold)).foregroundStyle(Theme.secondary) }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            Text(label).font(.app(13)).foregroundStyle(Theme.secondary)
            HStack(spacing: 6) {
                button("minus", "weniger") { change(max(0, value - step)) }
                button("plus", "mehr") { change(value + step) }
            }
        }
        .padding(8)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onAppear { text = Fmt.weight(value) }
        .onChange(of: value) { _, new in if !focused { text = Fmt.weight(new) } }
        .onChange(of: text) { _, new in
            guard focused, let number = Double(new.replacingOccurrences(of: ",", with: ".")), number.isFinite,
                  number >= 0, number < 1000 else { return }
            change(decimals ? number : number.rounded())
        }
        // Beim Antippen wird das Feld leer, damit du gleich die neue Zahl tippen kannst. Leer lassen = Zahl bleibt.
        .onChange(of: focused) { _, on in text = on ? "" : Fmt.weight(value) }
        .toolbar {
            if focused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focused = false }.fontWeight(.semibold)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: value)
    }

    private func button(_ icon: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 20, weight: .bold)).foregroundStyle(.primary)
                .frame(maxWidth: .infinity).frame(height: 52).control()
        }
        .buttonStyle(RowButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel("\(label) \(name)")
    }
}

enum Keyboard {
    static func hide() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Aktueller Puls. Ist der Wert älter als 2 Minuten, steht dabei, wie alt er ist, damit er nicht als „jetzt“ erscheint.
struct LiveHeartBadge: View {
    @EnvironmentObject private var health: HealthManager
    var now: Date
    var size: CGFloat = 14

    var body: some View {
        if let bpm = health.liveHeartRate, let date = health.liveHeartDate {
            let age = now.timeIntervalSince(date)
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").foregroundStyle(Theme.heart).symbolEffect(.pulse, isActive: age < 120)
                Text("\(Int(bpm))").monospacedDigit()
                if age >= 120 { Text("vor \(Int(age / 60)) Min.").foregroundStyle(Theme.secondary) }
            }
            .font(.app(size, .semibold))
            .opacity(age >= 600 ? 0.6 : 1)
            .accessibilityElement(children: .combine)
        }
    }
}
