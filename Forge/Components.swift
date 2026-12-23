import SwiftUI

// Bausteine, aus denen jeder Bildschirm besteht. Nur hier wird festgelegt, wie Karten, Knöpfe und Titel aussehen.

enum Space {
    static let page: CGFloat = 16
    static let gap: CGFloat = 12
}

// MARK: - Seite

/// Scrollbare Seite mit Titel, einheitlichem Rand und Abstand.
struct Page<Content: View>: View {
    var title: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.gap) {
                if let title {
                    VStack(alignment: .leading, spacing: 2) {
                        if let subtitle {
                            Text(subtitle).font(.app(15, .medium)).foregroundStyle(Theme.secondary)
                        }
                        Text(title).font(.display(36)).accessibilityAddTraits(.isHeader)
                            .lineLimit(2).minimumScaleFactor(0.8)
                    }
                    .padding(.top, 8).padding(.bottom, 4)
                }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Space.page)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
    }
}

// MARK: - Karten

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surface()
    }
}

extension View {
    /// Karten-Fläche: ruhig, ohne Schatten, mit feiner Kante.
    func surface(_ radius: CGFloat = Theme.cardRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(Theme.surface, in: shape).overlay(shape.strokeBorder(Theme.line, lineWidth: 1))
    }

    /// Fläche auf einer Karte (Felder, kleine Kästen).
    func control(_ radius: CGFloat = Theme.controlRadius) -> some View {
        background(Theme.control, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Hauptseite eines Tabs: ohne Navigationsleiste. Beim Scrollen verschwindet der Inhalt unter der Uhrzeit statt dahinter durchzulaufen.
    func tabRoot() -> some View {
        toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .top) {
                Color.clear.frame(height: 0).background(Theme.background, ignoresSafeAreaEdges: .top)
            }
    }

    /// Hauptknopf fest am unteren Rand, in Reichweite des Daumens.
    func bottomAction<Action: View>(@ViewBuilder _ action: () -> Action) -> some View {
        safeAreaInset(edge: .bottom) {
            action()
                .padding(.horizontal, Space.page).padding(.vertical, 8)
                .background(Theme.background, ignoresSafeAreaEdges: .bottom)
        }
    }

    /// Hintergrund für Listen und Formulare.
    func screenBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.background.ignoresSafeArea())
    }
}

/// Titel in einer Karte, rechts optional ein Wert oder ein Pfeil.
struct CardTitle: View {
    let text: String
    var trailing: String? = nil
    var chevron = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text).font(.app(17, .semibold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.app(14)).foregroundStyle(Theme.secondary) }
            if chevron { Chevron() }
        }
    }
}

/// Titel zwischen Karten.
struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.display(22, .bold)).accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing { Text(trailing).font(.app(14)).foregroundStyle(Theme.secondary) }
        }
        .padding(.top, 12)
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.secondary)
            .accessibilityHidden(true)
    }
}

/// Hinweis-Karte: Symbol, Titel, Text und optional Knöpfe darunter.
struct Notice<Actions: View>: View {
    let icon: String
    let title: String
    var text: String? = nil
    var tint: Color = Theme.accentText
    @ViewBuilder var actions: Actions

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(tint)
                    .frame(width: 24).padding(.top, 1).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.app(16, .semibold)).fixedSize(horizontal: false, vertical: true)
                    if let text {
                        Text(text).font(.app(14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            actions
        }
    }
}

extension Notice where Actions == EmptyView {
    init(icon: String, title: String, text: String? = nil, tint: Color = Theme.accentText) {
        self.init(icon: icon, title: title, text: text, tint: tint) { EmptyView() }
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 28, weight: .semibold)).foregroundStyle(Theme.secondary)
                .padding(.bottom, 4).accessibilityHidden(true)
            Text(title).font(.app(17, .semibold))
            Text(text).font(.app(15)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

// MARK: - Knöpfe

private struct PressEffect: ViewModifier {
    let pressed: Bool
    func body(content: Content) -> some View {
        content.scaleEffect(pressed ? 0.97 : 1).opacity(pressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}

/// Der eine wichtige Knopf pro Bildschirm.
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 56
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(18, .bold))
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(enabled ? Theme.onAccent : Theme.secondary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity).frame(minHeight: height)
            .background(enabled ? Theme.accent : Theme.control,
                        in: RoundedRectangle(cornerRadius: height * 0.32, style: .continuous))
            .modifier(PressEffect(pressed: configuration.isPressed))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 48
    var tint: Color = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(16, .semibold))
            .lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity).frame(minHeight: height)
            .control()
            .contentShape(Rectangle())
            .modifier(PressEffect(pressed: configuration.isPressed))
    }
}

/// Für antippbare Karten und Zeilen.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).modifier(PressEffect(pressed: configuration.isPressed))
    }
}

/// Runder Symbol-Knopf, mindestens 44 Punkte gross (gut zu treffen).
struct IconButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(.primary)
                .frame(width: size, height: size)
                .background(Theme.control, in: Circle())
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel(label)
    }
}

/// Auswahl aus wenigen Möglichkeiten, gleich breite Knöpfe nebeneinander.
struct ChoiceRow<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    let selection: Value?
    var height: CGFloat = 48
    let select: (Value) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.value) { option in
                let on = option.value == selection
                Button { select(option.value) } label: {
                    Text(option.label).font(.app(15, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(on ? Theme.onAccent : .primary)
                        .frame(maxWidth: .infinity).frame(minHeight: height)
                        .background(on ? Theme.accent : Theme.control,
                                    in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                }
                .buttonStyle(RowButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Kleine Teile

struct Chip: View {
    let text: String
    var icon: String? = nil
    var filled = false

    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }
            Text(text).font(.app(14, .semibold)).lineLimit(1)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .foregroundStyle(filled ? Theme.onAccent : .primary)
        .background(filled ? Theme.accent : Theme.control, in: Capsule())
    }
}

/// Zahl mit Beschriftung.
struct Stat: View {
    let value: String
    var unit: String? = nil
    let label: String
    var size: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.display(size)).lineLimit(1).minimumScaleFactor(0.6)
                if let unit { Text(unit).font(.app(14, .medium)).foregroundStyle(Theme.secondary) }
            }
            Text(label).font(.app(13)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Zeile „Beschriftung … Wert“.
struct ValueRow: View {
    let label: String
    let value: String
    var tint: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.app(15)).foregroundStyle(Theme.secondary)
            Spacer(minLength: 12)
            Text(value).font(.app(15, .semibold)).monospacedDigit().foregroundStyle(tint).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Veränderung in Prozent, mit Pfeil (nicht nur mit Farbe).
struct ChangeBadge: View {
    let percent: Double

    var body: some View {
        let n = Int(percent.rounded())
        HStack(spacing: 3) {
            Image(systemName: n > 0 ? "arrow.up" : (n < 0 ? "arrow.down" : "equal")).font(.system(size: 10, weight: .bold))
            Text("\(abs(n)) %").font(.app(13, .semibold)).monospacedDigit()
        }
        .foregroundStyle(n > 0 ? Theme.accentText : Theme.secondary)
        .accessibilityLabel(n >= 0 ? "plus \(n) Prozent" : "minus \(abs(n)) Prozent")
    }
}

/// Fortschrittsbalken.
struct ProgressTrack: View {
    let value: Double
    var color: Color = Theme.accent
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let fraction = value.isFinite ? min(1, max(0, value)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color).frame(width: fraction == 0 ? 0 : max(height, geo.size.width * fraction))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.35), value: value)
        .accessibilityHidden(true)
    }
}

struct MacroBar: View {
    let label: String
    let value: Double
    let goal: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(.app(14, .medium))
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(goal.rounded())) g").font(.app(14)).foregroundStyle(Theme.secondary).monospacedDigit()
            }
            ProgressTrack(value: goal > 0 ? value / goal : 0, color: color)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Ring: erreicht im Verhältnis zum Ziel.
struct GoalRing<Content: View>: View {
    let value: Double
    let goal: Double
    var lineWidth: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        let p = goal > 0 && value.isFinite ? min(1, max(0, value / goal)) : 0
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: p)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            content
        }
        .padding(lineWidth / 2)
        .animation(.easeOut(duration: 0.5), value: value)
    }
}

/// Woche Mo–So: Buchstabe des Trainings, geplante Tage mit Rand, heute hervorgehoben.
struct WeekStrip: View {
    let days: [AppStore.WeekDay]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(days) { day in cell(day) }
        }
    }

    private func cell(_ day: AppStore.WeekDay) -> some View {
        let cal = Calendar.current
        let today = cal.isDateInToday(day.date)
        let weekday = Fmt.weekdayShort[cal.component(.weekday, from: day.date)]
        let letter = day.letters.first
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 6) {
            Text(weekday).font(.app(13, today ? .bold : .medium)).foregroundStyle(today ? .primary : Theme.secondary)
            ZStack {
                shape.fill(letter != nil ? Theme.accent : (day.planned ? Theme.control : Color.clear))
                if day.planned && letter == nil { shape.strokeBorder(today ? Theme.accentText : Theme.track, lineWidth: today ? 2 : 1) }
                if let letter {
                    Text(letter).font(.display(20)).foregroundStyle(Theme.onAccent)
                } else {
                    Text("\(cal.component(.day, from: day.date))").font(.app(15, day.planned ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(day.planned ? .primary : Theme.secondary)
                }
            }
            .frame(height: 42)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Fmt.weekdayLong[cal.component(.weekday, from: day.date)]), "
                            + (letter.map { "Tag \($0) trainiert" } ?? (day.planned ? "Trainingstag" : "kein Training")))
    }
}

/// Link zu einem Erklärvideo.
struct VideoLink: View {
    let url: URL
    let source: String?

    var body: some View {
        Link(destination: url) {
            Label(source.map { "Video von \($0)" } ?? "Video ansehen", systemImage: "play.rectangle.fill")
        }
        .buttonStyle(SecondaryButtonStyle())
    }
}

// MARK: - Übungs-Info

/// Ausführung, Muskeln, Notiz und Verlauf einer Übung.
struct ExerciseInfoView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    private var video: (url: URL, source: String?)? {
        store.plans.lazy.flatMap(\.exercises)
            .first { $0.exerciseId == exercise.id && $0.videoURL != nil }
            .flatMap { pe in pe.videoURL.flatMap(URL.init(string:)).map { ($0, pe.videoSource) } }
    }

    private var searchURL: URL? {
        var c = URLComponents(string: "https://www.youtube.com/results")
        c?.queryItems = [URLQueryItem(name: "search_query", value: exercise.name + " Ausführung")]
        return c?.url
    }

    var body: some View {
        NavigationStack {
            Page {
                Text(exercise.name).font(.display(30)).fixedSize(horizontal: false, vertical: true)
                Text("\(exercise.equipment.name) · \(exercise.mechanic.name)").font(.app(15)).foregroundStyle(Theme.secondary)
                if ExerciseMedia.hasImages(exercise.id) {
                    ExerciseAnimationView(exerciseId: exercise.id)
                    if let note = ExerciseMedia.similarNote[exercise.id] {
                        Text(note).font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                }
                if let video { VideoLink(url: video.url, source: video.source) }
                if let searchURL {
                    Link(destination: searchURL) { Label("Auf YouTube suchen", systemImage: "magnifyingglass") }
                        .buttonStyle(SecondaryButtonStyle())
                }
                Card {
                    CardTitle(text: "Muskeln")
                    MuscleMapView(values: muscleValues, maxValue: 1, showLegend: false).frame(height: 250)
                    ValueRow(label: "Hauptmuskeln", value: exercise.primary.map(\.name).joined(separator: ", "))
                    if !exercise.secondary.isEmpty {
                        ValueRow(label: "Hilft mit", value: exercise.secondary.map(\.name).joined(separator: ", "))
                    }
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private var muscleValues: [Muscle: Double] {
        var values: [Muscle: Double] = [:]
        for m in exercise.secondary { values[m] = 0.4 }
        for m in exercise.primary { values[m] = 1 }
        return values
    }
}

/// Zahlenfeld. Nimmt Punkt und Komma an, egal welche Region das iPhone eingestellt hat.
struct NumberField: View {
    let label: String
    var unit: String? = nil
    var placeholder = "–"
    @Binding var value: Double?
    var decimals = true
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).font(.app(16))
            Spacer(minLength: 8)
            TextField(placeholder, text: $text)
                .keyboardType(decimals ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .font(.display(22))
                .focused($focused)
                .accessibilityLabel(label)
            if let unit { Text(unit).font(.app(15)).foregroundStyle(Theme.secondary) }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .control()
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .onAppear { text = value.map(Fmt.weight) ?? "" }
        .onChange(of: value) { _, new in if !focused { text = new.map(Fmt.weight) ?? "" } }
        .onChange(of: text) { _, new in
            guard focused else { return }
            if new.isEmpty { value = nil } else if let n = Double(new.replacingOccurrences(of: ",", with: ".")), n.isFinite, n >= 0 { value = n }
        }
        .onChange(of: focused) { _, on in if !on { text = value.map(Fmt.weight) ?? "" } }
    }
}
