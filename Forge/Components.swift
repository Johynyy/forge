import SwiftUI

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 24)
    }
}

/// Glas-Karte: halbtransparent über dem leuchtenden Hintergrund, mit feinem Lichtrand oben.
struct GlassCardModifier: ViewModifier {
    var radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Theme.card.opacity(scheme == .dark ? 0.62 : 0.72))
                }
            }
            .overlay(
                shape.stroke(LinearGradient(colors: [Color.primary.opacity(scheme == .dark ? 0.16 : 0.10),
                                                     Color.primary.opacity(0.03)],
                                            startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
            .shadow(color: .black.opacity(scheme == .dark ? 0.35 : 0.06), radius: 18, y: 8)
    }
}

extension View {
    func glassCard(radius: CGFloat = 24) -> some View { modifier(GlassCardModifier(radius: radius)) }
}

/// Leuchtender Hintergrund: dunkel mit weichen Farbflächen (Signalfarbe oben links, Violett oben rechts).
struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let strength = scheme == .dark ? 1.0 : 0.6
        ZStack {
            Theme.background
            RadialGradient(colors: [Theme.accent.opacity(0.22 * strength), .clear],
                           center: UnitPoint(x: 0.0, y: 0.0), startRadius: 0, endRadius: 420)
            RadialGradient(colors: [PlanPalette.colors[1].opacity(0.20 * strength), .clear],
                           center: UnitPoint(x: 1.05, y: 0.12), startRadius: 0, endRadius: 380)
            RadialGradient(colors: [PlanPalette.colors[3].opacity(0.08 * strength), .clear],
                           center: UnitPoint(x: 0.2, y: 1.0), startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(spacing: 7) {
                Circle().fill(Theme.accent).frame(width: 6, height: 6)
                    .shadow(color: Theme.accent.opacity(0.8), radius: 4)
                    .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 1 }
                Text(text.uppercased())
                    .font(.app(13, .bold))
                    .tracking(1.6)
                    .foregroundStyle(.secondary)
            }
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
            .background {
                if filled {
                    Capsule().fill(Theme.accent).shadow(color: Theme.accent.opacity(0.45), radius: 8, y: 2)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .overlay(Capsule().stroke(Color.primary.opacity(filled ? 0 : 0.10), lineWidth: 1))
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
                if ExerciseMedia.hasImages(exercise.id) {
                    ExerciseAnimationView(exerciseId: exercise.id)
                    if let note = ExerciseMedia.similarNote[exercise.id] {
                        Text(note).font(.app(12)).foregroundStyle(.secondary)
                    }
                }
                if let url = URL(string: "https://www.youtube.com/results?search_query="
                                 + (exercise.name + " Ausführung").addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed).orEmpty) {
                    Link(destination: url) {
                        Label("Video auf YouTube ansehen", systemImage: "play.rectangle.fill")
                            .font(.app(15, .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color(red: 0.9, green: 0.1, blue: 0.1), in: Capsule())
                    }
                }
                HStack(spacing: 8) {
                    Chip(text: exercise.equipment.name, filled: true)
                    Chip(text: exercise.mechanic.name)
                }
                MuscleMapView(values: Dictionary(uniqueKeysWithValues:
                    exercise.primary.map { ($0, 1.0) } + exercise.secondary.filter { !exercise.primary.contains($0) }.map { ($0, 0.45) }),
                    maxValue: 1, showLegend: false)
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
        self.scrollContentBackground(.hidden).background(AuroraBackground())
    }

    /// Einheitliche Karten-Optik für eigene Flächen (gleiche Ecken + feine Kante wie Card).
    func cardStyle(radius: CGFloat = 22) -> some View {
        self.glassCard(radius: radius)
    }
}

/// Farbige Leuchtfläche für Hero-Karten (modern statt einfarbig).
struct GlowBackground: View {
    let color: Color
    var radius: CGFloat = 26
    var body: some View {
        ZStack {
            Theme.card
            RadialGradient(colors: [color.opacity(0.65), color.opacity(0.0)], center: .topTrailing, startRadius: 10, endRadius: 380)
            RadialGradient(colors: [color.opacity(0.25), .clear], center: .bottomLeading, startRadius: 0, endRadius: 300)
            LinearGradient(colors: [color.opacity(0.14), .clear], startPoint: .top, endPoint: .bottom)
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .stroke(LinearGradient(colors: [color.opacity(0.7), color.opacity(0.15)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1.2))
        .shadow(color: color.opacity(0.25), radius: 24, y: 10)
    }
}

/// Fortschrittsbalken für Nährwerte.
struct MacroBar: View {
    let label: String
    let value: Double
    let goal: Double
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(.app(13, .bold))
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(goal.rounded())) g").font(.app(12)).foregroundStyle(.secondary).monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.15))
                    Capsule().fill(color).frame(width: geo.size.width * min(1, goal > 0 ? value / goal : 0))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Ring: gegessen im Verhältnis zum Ziel.
struct GoalRing: View {
    let value: Double
    let goal: Double
    var color: Color = Theme.accent
    var lineWidth: CGFloat = 14
    var body: some View {
        let p = goal > 0 ? value / goal : 0
        ZStack {
            Circle().stroke(color.opacity(0.14), lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(1, p))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if p > 1 {
                Circle().trim(from: 0, to: min(1, p - 1))
                    .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: lineWidth * 0.55, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .animation(.easeOut(duration: 0.6), value: value)
    }
}

/// Ring mit zwei Segmenten: Grundumsatz (grau) + aktive Kalorien (Signalfarbe).
struct CalorieRing: View {
    let active: Double
    let resting: Double
    var lineWidth: CGFloat = 14

    var body: some View {
        let total = max(active + resting, 1)
        let restFrac = resting / total
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle().trim(from: 0, to: restFrac)
                .stroke(Color.primary.opacity(0.35), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().trim(from: restFrac, to: 1)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "flame.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.accent)
        }
        .animation(.easeOut(duration: 0.6), value: active)
    }
}

/// Wochen-Leiste Mo–So: farbiger Punkt pro Training (Farbe des Plans), heute umrandet.
struct WeekStrip: View {
    let days: [(date: Date, planIndices: [Int])]
    /// Geplante Wochentage (1 = So … 7 = Sa) werden gestrichelt markiert.
    var plannedWeekdays: [Int] = []

    private static let letter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_CH")
        f.dateFormat = "EEEEE"
        return f
    }()

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                let isToday = Calendar.current.isDateInToday(day.date)
                let trained = !day.planIndices.isEmpty
                VStack(spacing: 6) {
                    Text(Self.letter.string(from: day.date))
                        .font(.app(12, .bold))
                        .foregroundStyle(isToday ? .primary : .secondary)
                    ZStack {
                        Circle()
                            .fill(trained ? PlanPalette.color(day.planIndices[0]) : Color.primary.opacity(0.07))
                        if trained {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(PlanPalette.onColor(day.planIndices[0]))
                        } else {
                            Text(Calendar.current.component(.day, from: day.date).description)
                                .font(.app(13, .bold))
                                .foregroundStyle(isToday ? .primary : .secondary)
                        }
                    }
                    .frame(width: 36, height: 36)
                    .overlay {
                        let planned = !trained && plannedWeekdays.contains(Calendar.current.component(.weekday, from: day.date))
                        if planned {
                            Circle().stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                        }
                    }
                    .overlay(Circle().stroke(isToday ? Color.primary : .clear, lineWidth: 2).padding(-3))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Farbiger Streifen links an einer Karte (für Plan-Farben).
struct ColorBar: View {
    let color: Color
    var body: some View {
        RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 6)
    }
}


extension Optional where Wrapped == String {
    var orEmpty: String { self ?? "" }
}
