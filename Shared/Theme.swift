import SwiftUI

enum Theme {
    /// Signalfarbe: elektrisches Limettengrün. Immer mit schwarzer Schrift darauf.
    /// Signalfarbe, im Profil wählbar (gespeichert unter "accentChoice").
    static var accent: Color { AccentChoice.current.color }
    /// Schriftfarbe auf der Signalfarbe (Schwarz auf hellen, Weiss auf dunklen Farben).
    static var onAccent: Color { AccentChoice.current.onColor }
    static let danger = Color(red: 1.0, green: 0.27, blue: 0.23)
    static let heart = Color(red: 1.0, green: 0.23, blue: 0.36)

    #if os(iOS)
    /// Dunkel: tiefes Schwarz mit leicht abgesetzten Karten. Hell: weisse Karten auf hellgrauem Grund.
    static let card = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.075, green: 0.078, blue: 0.09, alpha: 1)
        : UIColor.white })
    static let background = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1)
        : UIColor(red: 0.95, green: 0.95, blue: 0.965, alpha: 1) })
    /// Feine Kante um Karten.
    static let hairline = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(white: 1, alpha: 0.07)
        : UIColor(white: 0, alpha: 0.05) })
    #else
    static let card = Color.white.opacity(0.10)
    static let background = Color.black
    static let hairline = Color.white.opacity(0.08)
    #endif

    // Farben für Nährwerte
    static let protein = Color(red: 1.0, green: 0.55, blue: 0.17)   // Orange
    static let carbs = Color(red: 0.16, green: 0.85, blue: 0.80)    // Türkis
    static let fat = Color(red: 0.66, green: 0.45, blue: 1.0)       // Violett
}

enum AppWeight { case regular, bold, heavy }

extension Font {
    /// Handy: Arial. Uhr: Systemschrift (auf dem kleinen Display besser lesbar).
    static func app(_ size: CGFloat, _ weight: AppWeight = .regular, italic: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        #if os(watchOS)
        let w: Font.Weight = weight == .regular ? .regular : (weight == .bold ? .bold : .heavy)
        let f = Font.system(size: size, weight: w)
        return italic ? f.italic() : f
        #else
        let name: String
        switch (weight, italic) {
        case (.regular, false): name = "ArialMT"
        case (.regular, true): name = "Arial-ItalicMT"
        case (_, false): name = "Arial-BoldMT"
        case (_, true): name = "Arial-BoldItalicMT"
        }
        return Font.custom(name, size: size, relativeTo: style)
        #endif
    }
}

/// Grosser, kursiver Titel in Grossbuchstaben (sportlicher Look).
struct HeadlineText: View {
    let text: String
    var size: CGFloat = 34
    /// Kleiner Akzentstrich unter grossen Seitentiteln.
    var accentBar: Bool = true
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text.uppercased())
                .font(.app(size * 1.06, .heavy, italic: true, relativeTo: .largeTitle))
                .tracking(-1)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if accentBar && size >= 30 {
                Capsule()
                    .fill(LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.0)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: 56, height: 4)
            }
        }
    }
}

struct AccentButtonStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(compact ? 15 : 17, .bold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: compact ? nil : .infinity)
            .padding(.vertical, compact ? 10 : 16)
            .padding(.horizontal, compact ? 16 : 20)
            .background(
                Capsule().fill(LinearGradient(colors: [Theme.accent, Color(red: 0.95, green: 1.0, blue: 0.42)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(Capsule().stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.0)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .shadow(color: Theme.accent.opacity(configuration.isPressed ? 0.15 : 0.45), radius: configuration.isPressed ? 6 : 16, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(15, .bold))
            .foregroundStyle(.primary)
            .padding(.vertical, 11)
            .padding(.horizontal, 18)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.14), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Jeder Plan bekommt eine eigene Farbe (nach Position in der Liste: A, B, C …).
enum PlanPalette {
    static let colors: [Color] = [
        Theme.accent,                                   // Limette
        Color(red: 0.66, green: 0.45, blue: 1.0),       // Violett
        Color(red: 1.0, green: 0.55, blue: 0.17),       // Orange
        Color(red: 0.16, green: 0.85, blue: 0.80),      // Türkis
        Color(red: 1.0, green: 0.36, blue: 0.55)        // Pink
    ]
    /// Schriftfarbe auf der Planfarbe (Schwarz auf hellen, Weiss auf dunklen Farben).
    static let onColors: [Color] = [.black, .white, .black, .black, .white]

    /// Plan A nutzt immer die gewählte Signalfarbe, die anderen Pläne feste Farben.
    static func color(_ index: Int) -> Color {
        let i = ((index % colors.count) + colors.count) % colors.count
        return i == 0 ? Theme.accent : colors[i]
    }
    static func onColor(_ index: Int) -> Color {
        let i = ((index % onColors.count) + onColors.count) % onColors.count
        return i == 0 ? Theme.onAccent : onColors[i]
    }
}


/// Auswahl der Signalfarbe (Profil → Design).
enum AccentChoice: String, CaseIterable, Identifiable {
    case limette, gruen, blau, dunkelblau, orange, pink, violett
    var id: String { rawValue }

    static let storageKey = "accentChoice"
    /// Fest auf Limette (die Farbauswahl wurde wieder entfernt).
    static var current: AccentChoice { .limette }

    var name: String {
        switch self {
        case .limette: return "Limette"
        case .gruen: return "Grün"
        case .blau: return "Blau"
        case .dunkelblau: return "Dunkelblau"
        case .orange: return "Orange"
        case .pink: return "Pink"
        case .violett: return "Violett"
        }
    }

    var color: Color {
        switch self {
        case .limette: return Color(red: 0.80, green: 1.0, blue: 0.16)
        case .gruen: return Color(red: 0.16, green: 0.86, blue: 0.45)
        case .blau: return Color(red: 0.20, green: 0.55, blue: 1.0)
        case .dunkelblau: return Color(red: 0.16, green: 0.30, blue: 0.86)
        case .orange: return Color(red: 1.0, green: 0.55, blue: 0.17)
        case .pink: return Color(red: 1.0, green: 0.36, blue: 0.55)
        case .violett: return Color(red: 0.66, green: 0.45, blue: 1.0)
        }
    }

    var onColor: Color {
        switch self {
        case .limette, .gruen, .orange: return .black
        case .blau, .dunkelblau, .pink, .violett: return .white
        }
    }
}
