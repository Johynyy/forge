import SwiftUI
import AudioToolbox

/// Training auf dem Handy (falls die Uhr mal nicht dabei ist). Ohne Puls.
struct PhoneWorkoutView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: WorkoutSessionModel
    @State private var confirmEnd = false
    @State private var info: Exercise?
    @State private var restAlerted = false

    init(plan: WorkoutPlan, custom: [Exercise], lastSets: [String: [LoggedSet]]) {
        _model = StateObject(wrappedValue: WorkoutSessionModel(plan: plan, custom: custom, lastSets: lastSets))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                        HStack {
                            Text(Fmt.duration(ctx.date.timeIntervalSince(model.start)))
                                .font(.app(17, .bold)).monospacedDigit()
                            Spacer()
                            Text("\(model.doneSets)/\(model.totalSets) Sätze").font(.app(15)).foregroundStyle(.secondary)
                        }
                    }
                    ProgressView(value: Double(model.doneSets), total: Double(max(model.totalSets, 1)))
                        .tint(Theme.accent)

                    ForEach(Array(model.exercises.enumerated()), id: \.element.id) { e, ex in
                        exerciseCard(e, ex)
                    }
                }
                .padding(16)
                .padding(.bottom, 90)
            }
            .screenBackground()
            .overlay(alignment: .bottom) { restBar }
            .navigationTitle(model.planName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", role: .destructive) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Beenden") { confirmEnd = true }.bold()
                }
            }
            .confirmationDialog("Training beenden und speichern?", isPresented: $confirmEnd, titleVisibility: .visible) {
                Button("Speichern") {
                    let log = model.makeLog(end: Date(), avgHR: nil, maxHR: nil, energy: nil, source: "phone")
                    if !log.exercises.isEmpty { store.addLog(log) }
                    dismiss()
                }
                Button("Verwerfen", role: .destructive) { dismiss() }
            }
            .sheet(item: $info) { ExerciseInfoView(exercise: $0) }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func exerciseCard(_ e: Int, _ ex: DraftExercise) -> some View {
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(ex.name).font(.app(18, .bold))
                    Text("\(ex.repMin)–\(ex.repMax) Wdh · Pause \(Fmt.duration(TimeInterval(ex.restSeconds)))")
                        .font(.app(13)).foregroundStyle(.secondary)
                    if let note = ex.suggestionNote { Chip(text: note, filled: note.hasPrefix("Stärker")) }
                }
                Spacer()
                Button { info = store.exercise(ex.exerciseId) } label: { Image(systemName: "info.circle") }
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("SATZ").frame(width: 44, alignment: .leading)
                Text("KG").frame(maxWidth: .infinity)
                Text("WDH").frame(maxWidth: .infinity)
                Text("").frame(width: 44)
            }
            .font(.app(11, .bold)).foregroundStyle(.secondary)

            ForEach(Array(ex.sets.enumerated()), id: \.element.id) { s, set in
                setRow(e, s, set)
            }
            HStack {
                Button("+ Satz") { model.addSet(to: e) }
                Button("+ Dropsatz") { model.addSet(to: e, type: .drop) }
            }
            .buttonStyle(OutlineButtonStyle())
        }
    }

    private func setRow(_ e: Int, _ s: Int, _ set: DraftSet) -> some View {
        let workIndex = model.exercises[e].sets.prefix(s + 1).filter { $0.type == .normal }.count
        return HStack {
            Text(set.type == .normal ? "\(workIndex)" : set.type.short)
                .font(.app(16, .bold))
                .foregroundStyle(set.type == .normal ? .primary : .secondary)
                .frame(width: 44, alignment: .leading)
            TextField("0", value: $model.exercises[e].sets[s].weight, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(.app(18, .bold))
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            TextField("0", value: $model.exercises[e].sets[s].reps, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.app(18, .bold))
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            Button {
                if set.done { model.uncomplete(exercise: e, set: s) }
                else { model.complete(exercise: e, set: s); restAlerted = false; hideKeyboard() }
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(set.done ? Theme.onAccent : .secondary)
                    .frame(width: 44, height: 38)
                    .background(set.done ? Theme.accent : Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
        }
        .opacity(set.done ? 0.65 : 1)
        .contextMenu {
            Button(role: .destructive) { model.removeSet(exercise: e, set: s) } label: { Label("Satz löschen", systemImage: "trash") }
            Menu("Wie schwer? (optional)") {
                ForEach(0..<5) { r in
                    Button(r == 0 ? "Bis zum Versagen" : "Noch \(r) Wdh. möglich") { model.exercises[e].sets[s].rir = r }
                }
            }
        }
    }

    @ViewBuilder private var restBar: some View {
        if let end = model.restEnd {
            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                let left = end.timeIntervalSince(ctx.date)
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("PAUSE").font(.app(11, .bold)).tracking(1)
                        Text(left > 0 ? Fmt.duration(left) : "Los geht's!").font(.app(26, .heavy, italic: true)).monospacedDigit()
                    }
                    Spacer()
                    Button("+30 s") { model.addRest(30) }.buttonStyle(OutlineButtonStyle())
                    Button("Weiter") { model.skipRest() }.buttonStyle(AccentButtonStyle(compact: true))
                }
                .foregroundStyle(.white)
                .tint(.white)
                .padding(16)
                .background(.black, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 12)
                .onChange(of: left <= 0) { _, over in
                    if over && !restAlerted {
                        restAlerted = true
                        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                    }
                }
            }
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
