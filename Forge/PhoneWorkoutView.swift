import SwiftUI
import AudioToolbox
import UserNotifications

/// Training auf dem Handy: immer nur die aktuelle Übung im Fokus.
/// Übersicht über das ganze Training per Knopf oben rechts.
struct PhoneWorkoutView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: WorkoutSessionModel
    @State private var showOverview = false
    @State private var confirmEnd = false
    @State private var info: Exercise?
    @State private var finished: WorkoutLog?

    /// Kurzer Check vor dem Training (nicht im Screenshot-Modus).
    @State private var showCheckIn = !(DemoData.isEnabled && UserDefaults.standard.bool(forKey: "demoWorkout"))

    @State private var editingNote: Int?
    @State private var noteText = ""

    init(plan: WorkoutPlan, custom: [Exercise], lastSets: [String: [LoggedSet]], feelings: [String: String] = [:],
         plateaus: Set<String> = [], deload: Bool = false, machines: [GymMachine] = []) {
        let m = WorkoutSessionModel(plan: plan, custom: custom, lastSets: lastSets, feelings: feelings,
                                    plateaus: plateaus, deload: deload)
        for (i, pe) in plan.exercises.enumerated() {
            if let id = pe.machineId, let machine = machines.first(where: { $0.id == id }) {
                m.setMachine(i, name: machine.title, start: machine.startWeight, increment: machine.increment,
                             planHasIncrement: pe.increment != nil)
            }
        }
        _model = StateObject(wrappedValue: m)
    }

    private var color: Color { PlanPalette.color(store.planIndex(model.planId)) }
    private var onColor: Color { PlanPalette.onColor(store.planIndex(model.planId)) }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let finished {
                WorkoutSummaryView(log: finished, color: color, birthYear: store.settings.birthYear,
                                   healthAvailable: health.available) { feeling in
                    if let feeling { store.setFeeling(feeling, for: finished.id) }
                    dismiss()
                }
            } else if showCheckIn {
                CheckInView(planName: model.planName, color: color, onColor: onColor, health: health) { easyDay, readiness in
                    if model.isDeload {
                        // Lockere Woche ist schon leichter, nicht doppelt reduzieren.
                    } else if easyDay { model.applyEasyDay() } else { model.readiness = readiness }
                    withAnimation { showCheckIn = false }
                } onCancel: { dismiss() }
            } else {
                VStack(spacing: 0) {
                    header
                    progressBar.padding(.horizontal, 20).padding(.top, 10)
                    ScrollView {
                        if model.exercises.indices.contains(model.currentExercise) {
                            exerciseFocus(model.currentExercise)
                                .padding(20)
                                .id(model.currentExercise)
                                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                        removal: .opacity))
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    bottomBar
                }
                if model.restEnd != nil {
                    RestOverlay(model: model, color: color, onColor: onColor, health: health)
                        .transition(.opacity.combined(with: .scale(scale: 1.04)))
                        .zIndex(1)
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.restEnd != nil)
        .animation(.snappy, value: model.currentExercise)
        .sheet(isPresented: $showOverview) {
            WorkoutOverviewSheet(model: model, color: color, onFinish: { showOverview = false; finish() },
                                 onDiscard: { showOverview = false; dismiss() })
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
        .alert("Geräte-Einstellung", isPresented: Binding(get: { editingNote != nil }, set: { if !$0 { editingNote = nil } })) {
            TextField("z. B. Sitzhöhe 4, Griff Mitte", text: $noteText)
            Button("Sichern") {
                if let e = editingNote, model.exercises.indices.contains(e) {
                    let t = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
                    model.exercises[e].note = t.isEmpty ? nil : t
                    store.setNote(t, exerciseId: model.exercises[e].exerciseId, planId: model.planId)
                }
                editingNote = nil
            }
            Button("Abbrechen", role: .cancel) { editingNote = nil }
        } message: {
            Text("Wird im Plan gespeichert und beim nächsten Mal wieder angezeigt.")
        }
        .confirmationDialog("Training beenden?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Speichern und beenden") { finish() }
            Button("Verwerfen", role: .destructive) { dismiss() }
            Button("Weiter trainieren", role: .cancel) {}
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            health.startLiveHeart(since: model.start)
            // Nur für automatische Screenshots im Simulator: ersten Satz abschliessen → Pause.
            if DemoData.isEnabled && UserDefaults.standard.bool(forKey: "demoRest") && model.doneSets == 0 {
                model.complete(exercise: 0, set: model.currentSet)
            }
            if DemoData.isEnabled && UserDefaults.standard.bool(forKey: "demoSuperset"),
               let i = model.exercises.firstIndex(where: { $0.supersetWithNext == true }) {
                model.jump(toExercise: i)
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            health.stopLiveHeart()
            RestNotification.cancel()
            RestActivityController.end()
        }
        .onChange(of: model.restEnd) { _, end in
            if let end, let ex = model.current, let set = model.currentDraftSet {
                RestNotification.schedule(at: end, next: "\(ex.name): \(set.weight > 0 ? "\(Fmt.weight(set.weight)) kg × " : "")\(set.reps)")
                RestActivityController.start(end: end, plan: model.planName, nextExercise: ex.name,
                                             nextSet: set.weight > 0 ? "\(Fmt.weight(set.weight)) kg × \(set.reps)" : "\(set.reps) Wdh")
            } else {
                RestNotification.cancel()
                RestActivityController.end()
            }
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack {
            Button { confirmEnd = true } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .bold))
                    .frame(width: 40, height: 40).cardStyle(radius: 20)
            }
            .buttonStyle(.plain)
            Spacer()
            VStack(spacing: 1) {
                Text(model.planName).font(.app(15, .bold))
                TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                    HStack(spacing: 10) {
                        Text(Fmt.duration(ctx.date.timeIntervalSince(model.start)))
                            .font(.app(13)).monospacedDigit().foregroundStyle(.secondary)
                        LiveHeartBadge(now: ctx.date)
                    }
                }
            }
            Spacer()
            Button { showOverview = true } label: {
                Image(systemName: "list.bullet").font(.system(size: 15, weight: .bold))
                    .frame(width: 40, height: 40).cardStyle(radius: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    /// Ein Balken pro Übung: erledigt = Farbe, aktuell = halb, offen = grau.
    private var progressBar: some View {
        HStack(spacing: 4) {
            ForEach(Array(model.exercises.enumerated()), id: \.element.id) { i, ex in
                let done = ex.sets.filter(\.done).count
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.12))
                        Capsule().fill(color.opacity(i == model.currentExercise || done == ex.sets.count ? 1 : 0.6))
                            .frame(width: geo.size.width * CGFloat(done) / CGFloat(max(ex.sets.count, 1)))
                    }
                }
                .frame(height: i == model.currentExercise ? 6 : 4)
                .onTapGesture { model.jump(toExercise: i) }
            }
        }
        .frame(height: 6)
    }

    // MARK: Aktuelle Übung

    private func exerciseFocus(_ e: Int) -> some View {
        let ex = model.exercises[e]
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("ÜBUNG \(e + 1) VON \(model.exercises.count)")
                    .font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                Spacer()
                Button { info = store.exercise(ex.exerciseId) } label: {
                    Label("Info", systemImage: "info.circle").font(.app(13, .bold))
                }
                .foregroundStyle(.secondary)
            }
            HeadlineText(text: ex.name, size: 28)
            HStack(spacing: 8) {
                Chip(text: "\(ex.repMin)–\(ex.repMax) Wdh")
                Chip(text: ex.supersetWithNext == true ? "Ohne Pause →" : "Pause \(Fmt.duration(TimeInterval(ex.restSeconds)))")
                if let note = ex.suggestionNote { Chip(text: note, filled: note.hasPrefix("Stärker")) }
            }
            if let machine = ex.machineName {
                HStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(color)
                    Text(machine).font(.app(14, .bold)).lineLimit(1).minimumScaleFactor(0.8)
                    if let s = ex.machineStart, s > 0 {
                        Text("Start \(Fmt.weight(s)) kg").font(.app(12, .bold))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.primary.opacity(0.07), in: Capsule())
                    }
                }
            }
            let partners = model.supersetPartners(of: e)
            if !partners.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(onColor)
                        .frame(width: 34, height: 34)
                        .background(color, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SUPERSATZ").font(.app(11, .bold)).tracking(1.2).foregroundStyle(color)
                        Text("Abwechselnd mit \(partners.map(\.name).joined(separator: ", ")). Pause erst nach beiden Übungen.")
                            .font(.app(13)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            if ex.plateau == true {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Seit 3 Trainings kein Fortschritt", systemImage: "chart.line.flattrend.xyaxis")
                        .font(.app(14, .bold))
                    Text("Ganz normal, passiert allen. Bewährter Trick: heute 10 % weniger Gewicht, dafür sauber bis zum oberen Ende der Wiederholungen, und dich in 2–3 Wochen wieder hocharbeiten. Prüf auch Schlaf und Essen.")
                        .font(.app(13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button { withAnimation { model.resetAfterPlateau(e) } } label: {
                        Label("Heute −10 % Gewicht", systemImage: "arrow.down.circle.fill").font(.app(14, .bold))
                    }
                    .buttonStyle(OutlineButtonStyle())
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.carbs.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            Button {
                noteText = ex.note ?? ""
                editingNote = e
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: ex.note == nil ? "pin" : "pin.fill").foregroundStyle(color)
                    Text(ex.note ?? "Geräte-Einstellung merken (z. B. Sitzhöhe 4)")
                        .font(.app(ex.note == nil ? 13 : 15, ex.note == nil ? .regular : .bold))
                        .foregroundStyle(ex.note == nil ? .secondary : .primary)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "pencil").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                }
                .padding(12)
                .cardStyle(radius: 14)
            }
            .buttonStyle(.plain)

            if ExerciseMedia.hasImages(ex.exerciseId) {
                ExerciseAnimationView(exerciseId: ex.exerciseId)
            }

            if ex.sets.indices.contains(model.currentSet) && model.currentExercise == e {
                currentSetCard(e, model.currentSet)
            }

            VStack(spacing: 0) {
                ForEach(Array(ex.sets.enumerated()), id: \.element.id) { s, set in
                    setRow(e, s, set)
                    if s < ex.sets.count - 1 { Divider().padding(.leading, 44) }
                }
            }
            .padding(.vertical, 4)
            .cardStyle(radius: 18)

            HStack(spacing: 10) {
                Button { model.addSet(to: e) } label: { Label("Satz", systemImage: "plus") }
                Button { model.addSet(to: e, type: .drop) } label: { Label("Dropsatz", systemImage: "arrow.down.right") }
            }
            .buttonStyle(OutlineButtonStyle())
        }
    }

    private func setTitle(_ ex: DraftExercise, _ s: Int) -> String {
        let set = ex.sets[s]
        switch set.type {
        case .warmup: return "AUFWÄRMSATZ"
        case .drop: return "DROPSATZ"
        case .normal:
            let n = ex.sets.prefix(s + 1).filter { $0.type == .normal }.count
            return "SATZ \(n) VON \(ex.sets.filter { $0.type == .normal }.count)"
        }
    }

    /// Grosse Bedienung für den aktuellen Satz: Gewicht und Wiederholungen mit − / +.
    private func currentSetCard(_ e: Int, _ s: Int) -> some View {
        let ex = model.exercises[e]
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(setTitle(ex, s)).font(.app(12, .bold)).tracking(1.2).foregroundStyle(color)
                Spacer()
                if let start = ex.machineStart, start > 0 {
                    Text("Gesamt mit Gerät: \(Fmt.weight(ex.sets[s].weight + start)) kg")
                        .font(.app(12, .bold)).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                stepperBox("KG", value: $model.exercises[e].sets[s].weight, step: ex.increment, decimals: true)
                stepperBox("WDH", value: Binding(get: { Double(model.exercises[e].sets[s].reps) },
                                                 set: { model.exercises[e].sets[s].reps = max(0, Int($0.rounded())) }),
                           step: 1, decimals: false)
            }
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(color.opacity(0.7), lineWidth: 1.5))
    }

    private func stepperBox(_ label: String, value: Binding<Double>, step: Double, decimals: Bool) -> some View {
        VStack(spacing: 6) {
            Text(label).font(.app(11, .bold)).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                roundButton("minus") { value.wrappedValue = max(0, value.wrappedValue - step) }
                TextField("0", value: value, format: .number.precision(.fractionLength(0...(decimals ? 2 : 0))))
                    .keyboardType(decimals ? .decimalPad : .numberPad)
                    .multilineTextAlignment(.center)
                    .font(.app(30, .heavy, italic: true))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                roundButton("plus") { value.wrappedValue += step }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func roundButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 14, weight: .black))
                .frame(width: 36, height: 36)
                .background(Color.primary.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private func setRow(_ e: Int, _ s: Int, _ set: DraftSet) -> some View {
        let isCurrent = model.currentExercise == e && model.currentSet == s
        let label: String = set.type == .normal
            ? "\(model.exercises[e].sets.prefix(s + 1).filter { $0.type == .normal }.count)"
            : set.type.short
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(set.done ? color : (isCurrent ? color.opacity(0.18) : Color.primary.opacity(0.07)))
                if set.done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .black)).foregroundStyle(onColor)
                } else {
                    Text(label).font(.app(13, .bold)).foregroundStyle(isCurrent ? color : .secondary)
                }
            }
            .frame(width: 30, height: 30)
            Text(set.weight > 0 ? "\(Fmt.weight(set.weight)) kg × \(set.reps)" : "– kg × \(set.reps)")
                .font(.app(16, set.done || isCurrent ? .bold : .regular))
                .foregroundStyle(set.done || isCurrent ? .primary : .secondary)
            if let r = set.rir { Text(r == 0 ? "Versagen" : "\(r) im Tank").font(.app(12)).foregroundStyle(.secondary) }
            Spacer()
            if isCurrent { Text("JETZT").font(.app(10, .bold)).tracking(1).foregroundStyle(color) }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { model.currentExercise = e; model.currentSet = s }
        .contextMenu {
            if set.done {
                Button { model.uncomplete(exercise: e, set: s) } label: { Label("Als offen markieren", systemImage: "arrow.uturn.backward") }
            }
            Menu("Wie schwer war es? (optional)") {
                ForEach(0..<5) { r in
                    Button(r == 0 ? "Bis zum Versagen" : "Noch \(r) Wdh. möglich") { model.exercises[e].sets[s].rir = r }
                }
            }
            Button(role: .destructive) { model.removeSet(exercise: e, set: s) } label: { Label("Satz löschen", systemImage: "trash") }
        }
    }

    // MARK: Unten

    private var bottomBar: some View {
        let e = model.currentExercise
        let current = model.currentDraftSet
        return VStack(spacing: 10) {
            if model.isFinished {
                Button { finish() } label: { Label("Training beenden", systemImage: "flag.checkered") }
                    .buttonStyle(AccentButtonStyle())
            } else if let set = current, !set.done {
                Button {
                    hideKeyboard()
                    model.complete(exercise: e, set: model.currentSet)
                } label: {
                    Label(supersetNextName.map { "Satz fertig → \($0)" } ?? "Satz fertig", systemImage: "checkmark")
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .font(.app(18, .bold))
                        .foregroundStyle(onColor)
                        .frame(maxWidth: .infinity).padding(.vertical, 17)
                        .background(color, in: Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Button { model.moveToNextOpen() } label: { Label("Zum nächsten offenen Satz", systemImage: "arrow.right") }
                    .buttonStyle(AccentButtonStyle())
            }
            HStack {
                Button { model.jump(toExercise: max(0, e - 1)) } label: { Label("Zurück", systemImage: "chevron.left") }
                    .disabled(e == 0).opacity(e == 0 ? 0.3 : 1)
                Spacer()
                Button { model.jump(toExercise: min(model.exercises.count - 1, e + 1)) } label: {
                    HStack(spacing: 4) {
                        Text(model.nextExerciseName.map { "Nächste: \($0)" } ?? "Nächste")
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                    }
                }
                .disabled(e >= model.exercises.count - 1).opacity(e >= model.exercises.count - 1 ? 0.3 : 1)
            }
            .font(.app(14, .bold))
            .foregroundStyle(.secondary)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    /// Name der nächsten Übung, falls es im Supersatz ohne Pause weitergeht.
    private var supersetNextName: String? {
        let e = model.currentExercise
        let group = model.supersetGroup(of: e)
        guard group.count > 1, let pos = group.firstIndex(of: e) else { return nil }
        return group[(pos + 1)...].first { model.exercises[$0].sets.contains { !$0.done } }
            .map { model.exercises[$0].name }
    }

    private func finish() {
        let log = model.makeLog(end: Date(), avgHR: nil, maxHR: nil, energy: nil, source: "phone")
        if log.exercises.isEmpty { dismiss(); return }
        store.addLog(log)
        store.refreshReminders()
        if store.settings.saveToHealth {
            health.saveWorkout(start: log.start, end: log.end, planName: log.planName, sets: log.workSetCount, volume: log.volume)
        }
        withAnimation { finished = log }
        health.stopLiveHeart()
        loadHeart(for: log, retry: true)
    }

    /// Puls und Kalorien aus Apple Health. Die Uhr synchronisiert manchmal mit Verzögerung,
    /// darum nach 30 Sekunden noch einmal nachschauen.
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
            if retry {
                DispatchQueue.main.asyncAfter(deadline: .now() + 30) { loadHeart(for: log, retry: false) }
            }
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Pause (Vollbild)

struct RestOverlay: View {
    @ObservedObject var model: WorkoutSessionModel
    let color: Color
    let onColor: Color
    @ObservedObject var health: HealthManager

    var body: some View {
        ZStack {
            Color.black.opacity(0.97).ignoresSafeArea()
            RadialGradient(colors: [color.opacity(0.35), .clear], center: .top, startRadius: 20, endRadius: 520)
                .ignoresSafeArea()
            TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                let left = max(0, (model.restEnd ?? ctx.date).timeIntervalSince(ctx.date))
                let progress = model.restTotal > 0 ? left / Double(model.restTotal) : 0
                VStack(spacing: 26) {
                    Spacer()
                    Text(left > 0 ? "PAUSE" : "LOS GEHT'S")
                        .font(.app(15, .bold)).tracking(3).foregroundStyle(.white.opacity(0.7))
                    LiveHeartBadge(now: ctx.date, size: 20).environmentObject(health).colorScheme(.dark)
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.1), lineWidth: 14)
                        Circle().trim(from: 0, to: progress)
                            .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.25), value: progress)
                        Text(Fmt.duration(left))
                            .font(.app(68, .heavy, italic: true)).monospacedDigit()
                            .foregroundStyle(.white)
                    }
                    .frame(width: 250, height: 250)
                    HStack(spacing: 14) {
                        pill("−15 s") { model.addRest(-15) }
                        pill("+15 s") { model.addRest(15) }
                    }
                    if let ex = model.current, let set = model.currentDraftSet {
                        HStack(spacing: 12) {
                            ExerciseThumb(exerciseId: ex.exerciseId, size: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("ALS NÄCHSTES").font(.app(11, .bold)).tracking(1.2).foregroundStyle(.white.opacity(0.6))
                                Text(ex.name).font(.app(16, .bold)).foregroundStyle(.white).lineLimit(1)
                                Text(set.weight > 0 ? "\(Fmt.weight(set.weight)) kg × \(set.reps)" : "\(set.reps) Wdh")
                                    .font(.app(14)).foregroundStyle(.white.opacity(0.75))
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.horizontal, 24)
                    }
                    Spacer()
                    Button { model.skipRest() } label: {
                        Text(left > 0 ? "Pause überspringen" : "Weiter")
                            .font(.app(17, .bold)).foregroundStyle(onColor)
                            .frame(maxWidth: .infinity).padding(.vertical, 17)
                            .background(color, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 20)
                }
            }
        }
        .task(id: model.restEnd) {
            // Am Ende vibrieren und die Pause automatisch schliessen.
            guard let end = model.restEnd else { return }
            let wait = end.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard !Task.isCancelled, model.restEnd == end else { return }
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, model.restEnd == end else { return }
            model.skipRest()
        }
    }

    private func pill(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.app(15, .bold)).foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 11)
                .background(Color.white.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Übersicht

struct WorkoutOverviewSheet: View {
    @ObservedObject var model: WorkoutSessionModel
    @Environment(\.dismiss) private var dismiss
    let color: Color
    var onFinish: () -> Void
    var onDiscard: () -> Void
    @State private var reorder = false

    var body: some View {
        NavigationStack {
            if reorder {
                List {
                    Section {
                        ForEach(model.exercises) { ex in
                            HStack(spacing: 12) {
                                ExerciseThumb(exerciseId: ex.exerciseId, size: 40)
                                Text(ex.name).font(.app(15, .bold)).lineLimit(2)
                            }
                        }
                        .onMove { model.moveExercises(fromOffsets: $0, toOffset: $1) }
                    } footer: {
                        Text("Nur für heute. Die Reihenfolge im Plan änderst du unter Training → Plan → Reihenfolge.")
                            .font(.app(12))
                    }
                }
                .environment(\.editMode, .constant(.active))
                .navigationTitle("Reihenfolge heute")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { reorder = false }.bold() } }
            } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 0) {
                        stat("\(model.doneSets)/\(model.totalSets)", "Sätze")
                        TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                            stat(Fmt.duration(ctx.date.timeIntervalSince(model.start)), "Dauer")
                        }
                        stat(Fmt.number(model.exercises.flatMap(\.sets).filter { $0.done && $0.type != .warmup }
                            .reduce(0) { $0 + $1.weight * Double($1.reps) }), "kg bewegt")
                    }
                    .padding(16).cardStyle()

                    ForEach(Array(model.exercises.enumerated()), id: \.element.id) { i, ex in
                        let done = ex.sets.filter(\.done).count
                        Button {
                            model.jump(toExercise: i)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                ExerciseThumb(exerciseId: ex.exerciseId, size: 48)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ex.name).font(.app(16, .bold)).lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text("\(done)/\(ex.sets.count) Sätze").font(.app(13)).foregroundStyle(.secondary)
                                        if model.supersetGroup(of: i).count > 1 {
                                            Text("SUPERSATZ").font(.app(10, .bold)).tracking(0.8).foregroundStyle(color)
                                        }
                                    }
                                }
                                Spacer()
                                if done == ex.sets.count {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(color)
                                } else if i == model.currentExercise {
                                    Text("JETZT").font(.app(11, .bold)).tracking(1).foregroundStyle(color)
                                }
                            }
                            .padding(12)
                            .cardStyle(radius: 18)
                        }
                        .buttonStyle(.plain)
                    }

                    Button { reorder = true } label: { Label("Reihenfolge heute ändern", systemImage: "arrow.up.arrow.down") }
                        .buttonStyle(OutlineButtonStyle())
                    Button("Training beenden und speichern", action: onFinish)
                        .buttonStyle(AccentButtonStyle())
                        .padding(.top, 6)
                    Button("Abbrechen ohne Speichern", role: .destructive, action: onDiscard)
                        .font(.app(15)).frame(maxWidth: .infinity)
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Heutiges Training")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.app(20, .heavy, italic: true)).monospacedDigit()
            Text(label).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Abschluss

struct WorkoutSummaryView: View {
    let log: WorkoutLog
    let color: Color
    var birthYear: Int? = nil
    var healthAvailable = false
    /// Rückgabe: Gefühl ("leicht", "passt", "schwer") oder nil.
    var onDone: (String?) -> Void
    @State private var feeling: String?

    var body: some View {
        ZStack {
            RadialGradient(colors: [color.opacity(0.35), .clear], center: .top, startRadius: 10, endRadius: 500)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Spacer()
                Image(systemName: "trophy.fill").font(.system(size: 44)).foregroundStyle(color)
                HeadlineText(text: "Stark gemacht!", size: 40)
                Text(log.planName).font(.app(17, .bold)).foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    tile(Fmt.duration(log.duration), "Dauer")
                    tile("\(log.workSetCount)", "Sätze")
                    tile(Fmt.number(log.volume), "kg bewegt")
                }
                heartCard
                VStack(alignment: .leading, spacing: 10) {
                    Text("WIE WAR'S?").font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        feelingButton("leicht", "Zu leicht", "hare.fill")
                        feelingButton("passt", "Genau richtig", "hand.thumbsup.fill")
                        feelingButton("schwer", "Zu schwer", "tortoise.fill")
                    }
                    Text(feelingText).font(.app(13)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Fertig") { onDone(feeling) }.buttonStyle(AccentButtonStyle())
            }
            .padding(24)
        }
    }

    /// Puls aus Apple Health (von der Uhr). Ehrlich: ohne Training-App auf der Uhr misst sie nur alle paar Minuten.
    @ViewBuilder private var heartCard: some View {
        if let avg = log.avgHeartRate {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    tile("\(Int(avg))", "Ø Puls")
                    tile(log.maxHeartRate.map { "\(Int($0))" } ?? "–", "Max. Puls")
                    tile(log.activeEnergy.map { Fmt.number($0) } ?? "–", "kcal aktiv")
                }
                Text(heartText(avg: avg)).font(.app(13)).foregroundStyle(.secondary)
            }
        } else if healthAvailable && !DemoData.isEnabled {
            Label("Puls wird aus Apple Health geladen … Tipp: Starte auf der Uhr die Training-App mit „Traditionelles Krafttraining“, dann misst sie deinen Puls laufend.",
                  systemImage: "heart.fill")
                .font(.app(13)).foregroundStyle(.secondary)
        }
    }

    private func heartText(avg: Double) -> String {
        guard let year = birthYear else {
            return "Gib im Profil dein Geburtsjahr an, dann zeigt FORGE dir, wie intensiv das Training war."
        }
        let age = Calendar.current.component(.year, from: Date()) - year
        let maxHR = Double(220 - age)
        let pct = Int((avg / maxHR * 100).rounded())
        let level: String
        switch pct {
        case ..<55: level = "eher locker. Normal fürs Krafttraining, die Pausen senken den Schnitt."
        case 55..<70: level = "mittel. Typisch für Krafttraining mit Pausen."
        default: level = "hoch. Du hast richtig Gas gegeben."
        }
        return "Ø \(pct) % deines geschätzten Maximalpulses (220 − Alter): \(level) Das ist eine Schätzung, kein medizinischer Wert."
    }

    private var feelingText: String {
        switch feeling {
        case "leicht": return "Beim nächsten Mal steigert FORGE schneller, sobald du im Wdh-Bereich bist."
        case "schwer": return "Beim nächsten Mal bleibt das Gewicht gleich, bis es sich besser anfühlt."
        case "passt": return "Perfekt. Es geht weiter wie geplant."
        default: return "Deine Antwort passt die Gewichte fürs nächste Mal an."
        }
    }

    private func feelingButton(_ value: String, _ label: String, _ icon: String) -> some View {
        Button { feeling = value } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 18, weight: .bold))
                Text(label).font(.app(12, .bold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(feeling == value ? Theme.onAccent : .primary)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(feeling == value ? color : Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func tile(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(v).font(.app(22, .heavy, italic: true)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(l).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardStyle(radius: 18)
    }
}


/// Mitteilung am Ende der Pause, falls das iPhone gesperrt ist (dann vibriert es trotzdem).
enum RestNotification {
    private static let id = "forge-rest-end"

    static func schedule(at date: Date, next: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let seconds = date.timeIntervalSinceNow
        guard seconds > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Pause vorbei 💪"
        content.body = "Als Nächstes: \(next)"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}


// MARK: - Check vor dem Training

/// Drei kurze Fragen. Bei schlechter Tagesform schlägt FORGE einen leichteren Tag vor.
struct CheckInView: View {
    let planName: String
    let color: Color
    let onColor: Color
    var health: HealthManager? = nil
    var onStart: (_ easyDay: Bool, _ readiness: String) -> Void
    var onCancel: () -> Void

    @State private var sleepText: String?
    @State private var recoveryText: String?
    @State private var recoveryIcon = "heart.fill"
    @State private var loaded = false

    @State private var soreness = 0   // 0 keiner, 1 leicht, 2 stark
    @State private var sleep = 0      // 0 gut, 1 okay, 2 schlecht
    @State private var energy = 0     // 0 top, 1 normal, 2 müde
    @State private var acceptEasy = true

    private var score: Int { soreness + sleep + energy }
    private var suggestEasy: Bool { score >= 4 || soreness == 2 && score >= 3 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Button { onCancel() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .bold))
                            .frame(width: 40, height: 40).cardStyle(radius: 20)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(planName.uppercased()).font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                    HeadlineText(text: "Wie geht's dir heute?", size: 30)
                }
                question("Muskelkater?", ["Keiner", "Leicht", "Stark"], $soreness)
                question("Wie hast du geschlafen?", ["Gut", "Okay", "Schlecht"], $sleep)
                if let sleepText { hint(sleepText, "bed.double.fill") }
                question("Energie?", ["Top", "Normal", "Müde"], $energy)
                if let recoveryText { hint(recoveryText, recoveryIcon) }

                VStack(alignment: .leading, spacing: 8) {
                    if suggestEasy {
                        Label("Heute lieber ein leichter Tag", systemImage: "leaf.fill").font(.app(16, .bold))
                        Text("−10 % Gewicht und ein Satz weniger pro Übung. Muskeln wachsen in der Erholung, nicht nur im Training.")
                            .font(.app(13)).foregroundStyle(.secondary)
                        Toggle("Leichter Tag", isOn: $acceptEasy).font(.app(15, .bold)).tint(color)
                    } else if score == 0 {
                        Label("Top in Form!", systemImage: "bolt.fill").font(.app(16, .bold))
                        Text("Heute ist ein guter Tag für neue Rekorde. Versuch das obere Ende der Wiederholungen.")
                            .font(.app(13)).foregroundStyle(.secondary)
                    } else {
                        Label("Alles normal", systemImage: "checkmark.circle.fill").font(.app(16, .bold))
                        Text("Training wie geplant.").font(.app(13)).foregroundStyle(.secondary)
                    }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).cardStyle()

                Button {
                    let easy = suggestEasy && acceptEasy
                    onStart(easy, easy ? "leicht" : (score == 0 ? "top" : "normal"))
                } label: {
                    Label("Los geht's", systemImage: "play.fill")
                        .font(.app(18, .bold)).foregroundStyle(onColor)
                        .frame(maxWidth: .infinity).padding(.vertical, 17)
                        .background(color, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .onAppear(perform: loadHealth)
    }

    private func hint(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.app(13)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    /// Schlaf und Erholung von der Uhr (über Apple Health) vorausfüllen. Du kannst alles noch ändern.
    private func loadHealth() {
        guard !loaded, let health, !DemoData.isEnabled else { return }
        loaded = true
        health.lastNightSleep { seconds in
            guard let seconds else { return }
            let h = Int(seconds) / 3600, m = (Int(seconds) % 3600) / 60
            sleep = seconds >= 7 * 3600 ? 0 : (seconds >= 6 * 3600 ? 1 : 2)
            sleepText = "Laut Uhr: \(h) h \(m) min geschlafen. Vorausgewählt, du kannst es ändern."
        }
        health.recovery { hrv, hrvAvg, rhr, rhrAvg in
            // Punkte: HRV deutlich unter Schnitt oder Ruhepuls deutlich darüber = schlechtere Erholung.
            var minus = 0, plus = 0
            var parts: [String] = []
            if let hrv, let hrvAvg, hrvAvg > 0 {
                let d = (hrv - hrvAvg) / hrvAvg
                if d < -0.15 { minus += 1 } else if d > 0.10 { plus += 1 }
                parts.append("HRV \(Int(hrv)) ms (Schnitt \(Int(hrvAvg)))")
            }
            if let rhr, let rhrAvg {
                let d = rhr - rhrAvg
                if d > 4 { minus += 1 } else if d < -2 { plus += 1 }
                parts.append("Ruhepuls \(Int(rhr)) (Schnitt \(Int(rhrAvg)))")
            }
            guard !parts.isEmpty else { return }
            let verdict: String
            if minus >= 1 {
                verdict = "Erholung eher tief"
                recoveryIcon = "battery.25percent"
                energy = max(energy, minus >= 2 ? 2 : 1)
            } else if plus >= 1 {
                verdict = "Gut erholt"
                recoveryIcon = "battery.100percent"
            } else {
                verdict = "Erholung normal"
                recoveryIcon = "battery.75percent"
                energy = max(energy, 1)
            }
            recoveryText = "\(verdict): " + parts.joined(separator: ", ") + ". Schätzung aus Uhr-Daten, kein medizinischer Wert."
        }
    }

    private func question(_ title: String, _ options: [String], _ value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.app(16, .bold))
            HStack(spacing: 8) {
                ForEach(options.indices, id: \.self) { i in
                    Button { value.wrappedValue = i } label: {
                        Text(options[i]).font(.app(14, .bold))
                            .foregroundStyle(value.wrappedValue == i ? onColor : .primary)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(value.wrappedValue == i ? color : Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}


// MARK: - Live-Puls

/// Zeigt den aktuellen Puls. Ist der Wert älter als 2 Minuten, steht dabei, wie alt er ist,
/// damit kein alter Wert als „jetzt“ erscheint.
struct LiveHeartBadge: View {
    @EnvironmentObject var health: HealthManager
    var now: Date
    var size: CGFloat = 13

    var body: some View {
        if let bpm = health.liveHeartRate, let date = health.liveHeartDate {
            let age = now.timeIntervalSince(date)
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, isActive: age < 120)
                Text("\(Int(bpm))").monospacedDigit()
                if age >= 120 {
                    Text("vor \(Int(age / 60)) min").foregroundStyle(.secondary)
                }
            }
            .font(.app(size, .bold))
            .opacity(age >= 600 ? 0.5 : 1)
        }
    }
}
