import SwiftUI

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text.uppercased())
                .font(.app(13, .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
            Spacer()
            if let trailing {
                Text(trailing).font(.app(13)).foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }
}

struct BigNumber: View {
    let value: String
    let unit: String
    var label: String? = nil
    var size: CGFloat = 40
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.app(size, .heavy, italic: true)).monospacedDigit()
                Text(unit).font(.app(15, .bold)).foregroundStyle(.secondary)
            }
            if let label { Text(label).font(.app(13)).foregroundStyle(.secondary) }
        }
    }
}

struct Chip: View {
    let text: String
    var filled = false
    var body: some View {
        Text(text)
            .font(.app(13, .bold))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(filled ? Theme.onAccent : .primary)
            .background(filled ? Theme.accent : Color.primary.opacity(0.07), in: Capsule())
    }
}

struct ChangeBadge: View {
    let percent: Double
    var body: some View {
        let up = percent >= 0
        Text("\(up ? "+" : "")\(Int(percent.rounded())) %")
            .font(.app(12, .bold))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .foregroundStyle(up ? Theme.onAccent : .white)
            .background(up ? Theme.accent : Theme.danger.opacity(0.85), in: Capsule())
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 34, weight: .bold))
            Text(title).font(.app(18, .bold))
            Text(text).font(.app(15)).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }
}

/// Info zu einer Übung: Muskeln, Gerät, Typ. (Animationen folgen in Version 3.)
struct ExerciseInfoView: View {
    let exercise: Exercise
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HeadlineText(text: exercise.name, size: 28)
                HStack(spacing: 8) {
                    Chip(text: exercise.equipment.name, filled: true)
                    Chip(text: exercise.mechanic.name)
                }
                MuscleMapView(values: Dictionary(uniqueKeysWithValues:
                    exercise.primary.map { ($0, 1.0) } + exercise.secondary.filter { !exercise.primary.contains($0) }.map { ($0, 0.45) }),
                    maxValue: 1)
                    .frame(height: 260)
                SectionTitle(text: "Hauptmuskeln")
                Text(exercise.primary.map(\.name).joined(separator: ", ")).font(.app(17, .bold))
                if !exercise.secondary.isEmpty {
                    SectionTitle(text: "Unterstützend")
                    Text(exercise.secondary.map(\.name).joined(separator: ", ")).font(.app(17))
                }
            }
            .padding(20)
        }
        .presentationDetents([.medium, .large])
    }
}

extension View {
    func screenBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Theme.background)
    }
}
