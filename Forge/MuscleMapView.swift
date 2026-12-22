import SwiftUI

/// Muskel-Körperbild (vorne + hinten) mit echten Muskelformen.
/// Farbe: grau = nicht trainiert, hellrot = wenig, dunkelrot = sehr viel.
struct MuscleMapView: View {
    let values: [Muscle: Double]
    let maxValue: Double
    var showLegend = true

    /// Welche Muskeln eine Form im Bild darstellt (es zählt der höchste Wert).
    /// Die Schulter vorne zeigt vordere + seitliche, hinten hintere + seitliche Schulter.
    private static func muscles(for key: String, front: Bool) -> [Muscle]? {
        switch key {
        case "chest": return [.brust]
        case "abs": return [.bauch]
        case "obliques": return [.seitBauch]
        case "biceps": return [.bizeps]
        case "triceps": return [.trizeps]
        case "forearm": return [.unterarme]
        case "deltoids": return front ? [.schulterVorne, .schulterSeite] : [.schulterHinten, .schulterSeite]
        case "trapezius": return [.trapez]
        case "upper-back": return [.latissimus, .obererRuecken]
        case "lower-back": return [.untererRuecken]
        case "gluteal": return [.gesaess, .abduktoren]
        case "quadriceps": return [.quadrizeps]
        case "hamstring": return [.beinbizeps]
        case "adductors": return [.adduktoren]
        case "calves": return [.waden]
        default: return nil // Kopf, Haare, Hals, Hände, Füsse, Knie, Schienbein
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                figure(BodyMapData.front, front: true, label: "Vorne")
                figure(BodyMapData.back, front: false, label: "Hinten")
            }
            if showLegend {
                HStack(spacing: 8) {
                    Text("wenig").font(.app(13)).foregroundStyle(Theme.secondary)
                    LinearGradient(colors: [Self.heat(0.05), Self.heat(0.5), Self.heat(1)], startPoint: .leading, endPoint: .trailing)
                        .frame(height: 8).clipShape(Capsule())
                    Text("sehr viel").font(.app(13)).foregroundStyle(Theme.secondary)
                }
            }
        }
    }

    private func figure(_ shapes: [BodyMapData.Shape], front: Bool, label: String) -> some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                let w = BodyMapData.width, h = BodyMapData.height
                let scale = min(size.width / w, size.height / h)
                ctx.translateBy(x: (size.width - w * scale) / 2, y: 0)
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
                    ctx.fill(path, with: .color(color(for: shape.key, front: front)))
                }
            }
            .aspectRatio(0.5, contentMode: .fit)
            .accessibilityHidden(true)
            Text(label).font(.app(13)).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func color(for key: String, front: Bool) -> Color {
        guard let muscles = Self.muscles(for: key, front: front) else { return Color.primary.opacity(0.10) }
        let v = muscles.map { values[$0] ?? 0 }.max() ?? 0
        guard v > 0 else { return Color.primary.opacity(0.20) }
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
