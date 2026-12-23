import SwiftUI

/// Alle Übungen des laufenden Trainings: springen, umsortieren, beenden.
struct WorkoutOverviewSheet: View {
    @ObservedObject var model: WorkoutSessionModel
    @Environment(\.dismiss) private var dismiss
    let onFinish: () -> Void
    let onDiscard: () -> Void
    @State private var reorder = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Group { if reorder { reorderList } else { overview } }
                .navigationTitle(reorder ? "Reihenfolge heute" : model.planName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") { if reorder { reorder = false } else { dismiss() } }
                    }
                }
        }
        .confirmationDialog("Training wirklich verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive, action: onDiscard)
        } message: {
            Text("\(model.doneSets) Sätze werden nicht gespeichert.")
        }
    }

    private var reorderList: some View {
        List {
            Section {
                ForEach(model.exercises) { ex in
                    HStack(spacing: 12) {
                        ExerciseThumb(exerciseId: ex.exerciseId, size: 44)
                        Text(ex.name).font(.app(16, .medium)).lineLimit(2)
                    }
                }
                .onMove { model.moveExercises(fromOffsets: $0, toOffset: $1) }
                .listRowBackground(Theme.surface)
            } footer: {
                Text("Gilt nur für heute, zum Beispiel wenn ein Gerät besetzt ist. Den Plan selbst änderst du unter Training.")
                    .font(.app(13))
            }
        }
        .environment(\.editMode, .constant(.active))
        .screenBackground()
    }

    private var overview: some View {
        Page {
            Card {
                HStack {
                    Stat(value: "\(model.doneSets)/\(model.totalSets)", label: "Sätze")
                    TimelineView(.periodic(from: model.start, by: 1)) { ctx in
                        Stat(value: Fmt.duration(ctx.date.timeIntervalSince(model.start)), label: "Dauer")
                    }
                    Stat(value: Fmt.number(model.volume), unit: "kg", label: "bewegt")
                }
            }
            Card(padding: 8, spacing: 0) {
                ForEach(Array(model.exercises.enumerated()), id: \.element.id) { i, ex in
                    Button {
                        model.jump(toExercise: i)
                        dismiss()
                    } label: { row(i, ex) }
                    .buttonStyle(RowButtonStyle())
                }
            }
            Button { reorder = true } label: { Label("Reihenfolge heute ändern", systemImage: "arrow.up.arrow.down") }
                .buttonStyle(SecondaryButtonStyle())
            Button("Speichern und beenden", action: onFinish).buttonStyle(PrimaryButtonStyle())
                .disabled(model.doneSets == 0)
            Button("Training verwerfen") { confirmDiscard = true }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.danger))
        }
    }

    private func row(_ i: Int, _ ex: DraftExercise) -> some View {
        let current = i == model.currentExercise
        return HStack(spacing: 12) {
            ExerciseThumb(exerciseId: ex.exerciseId, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(ex.name).font(.app(16, .semibold)).lineLimit(2).multilineTextAlignment(.leading)
                Text("\(ex.doneCount) von \(ex.sets.count) Sätzen\(model.supersetGroup(of: i).count > 1 ? " · Supersatz" : "")")
                    .font(.app(14)).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            if ex.isDone {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.accentText)
                    .accessibilityLabel("fertig")
            } else if current {
                Text("Jetzt").font(.app(14, .semibold)).foregroundStyle(Theme.accentText)
            }
        }
        .padding(8)
        .background(current ? Theme.control : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
