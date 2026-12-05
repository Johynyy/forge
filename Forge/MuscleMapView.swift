import SwiftUI

/// Muskel-Körperbild (vorne + hinten) mit echten Muskelformen.
/// Farbe: grau = nicht trainiert, hellrot = wenig, dunkelrot = sehr viel.
struct MuscleMapView: View {
    let values: [Muscle: Double]
    let maxValue: Double
    var showLegend = true

    /// Welche Muskeln eine Form im Bild darstellt (es zählt der höchste Wert).
    private static let mapping: [String: [Muscle]] = [
        "CHEST": [.brust],
        "OBLIQUES": [.seitBauch],
        "ABS": [.bauch],
        "BICEPS": [.bizeps],
        "TRICEPS": [.trizeps],
        "NECK": [.trapez],
        "TRAPEZIUS": [.trapez],
        "FRONT_DELTOIDS": [.schulterVorne, .schulterSeite],
        "BACK_DELTOIDS": [.schulterHinten, .schulterSeite],
        "UPPER_BACK": [.latissimus, .obererRuecken],
        "LOWER_BACK": [.untererRuecken],
        "FOREARM": [.unterarme],
        "QUADRICEPS": [.quadrizeps],
        "HAMSTRING": [.beinbizeps],
        "GLUTEAL": [.gesaess, .abduktoren],
        "ABDUCTORS": [.adduktoren],
        "ABDUCTOR": [.adduktoren],
        "CALVES": [.waden],
        "LEFT_SOLEUS": [.waden],
        "RIGHT_SOLEUS": [.waden]
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                figure(BodyMapData.front, label: "VORNE")
                figure(BodyMapData.back, label: "HINTEN")
            }
            if showLegend {
                HStack(spacing: 8) {
                    Text("wenig").font(.app(11)).foregroundStyle(.secondary)
                    LinearGradient(colors: [Self.heat(0.05), Self.heat(0.5), Self.heat(1)], startPoint: .leading, endPoint: .trailing)
                        .frame(height: 8).clipShape(Capsule())
                    Text("sehr viel").font(.app(11)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func figure(_ shapes: [BodyMapData.Shape], label: String) -> some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                let scale = min(size.width / 100, size.height / 200)
                ctx.translateBy(x: (size.width - 100 * scale) / 2, y: 0)
                ctx.scaleBy(x: scale, y: scale)
                for shape in shapes {
                    var path = Path()
                    let p = shape.points
                    guard p.count >= 6 else { continue }
                    path.move(to: CGPoint(x: p[0], y: p[1]))
                    var i = 2
                    while i + 1 < p.count {
                        path.addLine(to: CGPoint(x: p[i], y: p[i + 1]))
                        i += 2
                    }
                    path.closeSubpath()
                    ctx.fill(path, with: .color(color(for: shape.key)))
                }
            }
            .aspectRatio(0.5, contentMode: .fit)
            Text(label).font(.app(11, .bold)).tracking(1.2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func color(for key: String) -> Color {
        guard let muscles = Self.mapping[key] else { return Color.primary.opacity(0.08) } // Kopf, Knie
        let v = muscles.map { values[$0] ?? 0 }.max() ?? 0
        guard v > 0 else { return Color.primary.opacity(0.14) }
        return Self.heat(min(1, v / max(maxValue, 0.01)))
    }

    /// Hellrot → Rot → Dunkelrot.
    static func heat(_ t: Double) -> Color {
        let light = (1.0, 0.72, 0.70), mid = (0.95, 0.22, 0.20), dark = (0.55, 0.0, 0.05)
        func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ f: Double) -> Color {
            Color(red: a.0 + (b.0 - a.0) * f, green: a.1 + (b.1 - a.1) * f, blue: a.2 + (b.2 - a.2) * f)
        }
        let x = max(0, min(1, t))
        return x < 0.5 ? mix(light, mid, x * 2) : mix(mid, dark, (x - 0.5) * 2)
    }
}
