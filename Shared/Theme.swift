import SwiftUI

/// Farben von FORGE. Eine Signalfarbe (Limette) für alles, was man drücken soll oder geschafft hat.
/// Alles andere ist ruhig: Grautöne mit einem Hauch Grün.
enum Theme {
    /// Signalfarbe für Flächen. Darauf steht immer `onAccent` (fast Schwarz).
    static let accent = Color(red: 0.78, green: 0.98, blue: 0.20)
    static let onAccent = Color(red: 0.05, green: 0.08, blue: 0.02)

    #if os(iOS)
    private static func dynamic(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
        Color(uiColor: UIColor { t in
            let c = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
    /// Signalfarbe als Schrift, Linie oder Symbol. Im hellen Modus dunkelgrün, weil Limette auf Weiss nicht lesbar ist.
    static let accentText = dynamic((0.20, 0.42, 0.02), (0.78, 0.98, 0.20))
    static let background = dynamic((0.945, 0.953, 0.933), (0.035, 0.043, 0.035))
    /// Karten.
    static let surface = dynamic((1, 1, 1), (0.086, 0.098, 0.086))
    /// Knöpfe, Felder und Flächen auf Karten.
    static let control = dynamic((0.918, 0.929, 0.902), (0.149, 0.165, 0.149))
    /// Leere Balken und Ringe.
    static let track = dynamic((0.875, 0.890, 0.855), (0.180, 0.200, 0.180))
    static let line = dynamic((0.890, 0.902, 0.875), (0.150, 0.165, 0.150))
    /// Zweite Schriftfarbe, auf allen Flächen gut lesbar.
    static let secondary = dynamic((0.345, 0.380, 0.325), (0.640, 0.680, 0.625))
    static let warning = dynamic((0.640, 0.360, 0.0), (1.0, 0.730, 0.270))
    static let danger = dynamic((0.780, 0.130, 0.110), (1.0, 0.420, 0.380))
    // Nährwerte: drei gut unterscheidbare Grüntöne, immer zusammen mit dem Namen.
    static let protein = dynamic((0.420, 0.720, 0.050), (0.78, 0.98, 0.20))
    static let carbs = dynamic((0.050, 0.520, 0.330), (0.240, 0.780, 0.500))
    static let fat = dynamic((0.060, 0.400, 0.450), (0.330, 0.640, 0.700))
    #else
    static let accentText = accent
    static let background = Color.black
    static let surface = Color.white.opacity(0.11)
    static let control = Color.white.opacity(0.16)
    static let track = Color.white.opacity(0.18)
    static let line = Color.white.opacity(0.10)
    static let secondary = Color.white.opacity(0.68)
    static let warning = Color(red: 1.0, green: 0.73, blue: 0.27)
    static let danger = Color(red: 1.0, green: 0.42, blue: 0.38)
    #endif
    static let heart = Color(red: 1.0, green: 0.25, blue: 0.36)

    /// Ecken: Karten 20, Knöpfe und Felder 14.
    static let cardRadius: CGFloat = 20
    static let controlRadius: CGFloat = 14
}

extension Font {
    /// Textschrift (San Francisco, wie iOS selbst). Wächst mit der Schriftgrösse aus den iPhone-Einstellungen.
    static func app(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight)
    }

    /// Zahlen und Titel: schmal und kräftig, wie auf einer Anzeigetafel. Ziffern sind gleich breit und springen nicht.
    static func display(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: scaled(size), weight: weight).width(.condensed).monospacedDigit()
    }

    private static func scaled(_ size: CGFloat) -> CGFloat {
        #if os(iOS)
        // Grosse Schrift wächst weniger stark, damit nichts abgeschnitten wird.
        min(UIFontMetrics(forTextStyle: .body).scaledValue(for: size), size * (size >= 28 ? 1.15 : 1.4))
        #else
        size
        #endif
    }
}

/// Buchstabe des Trainingstags (A, B, C). Gefüllt = als Nächstes oder geschafft.
struct PlanBadge: View {
    let letter: String
    var size: CGFloat = 48
    var filled = false

    var body: some View {
        Text(letter)
            .font(.system(size: size * 0.58, weight: .black).width(.condensed))
            .foregroundStyle(filled ? Theme.onAccent : .primary)
            .frame(width: size, height: size)
            .background(filled ? Theme.accent : Theme.control, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityLabel("Tag \(letter)")
    }
}
