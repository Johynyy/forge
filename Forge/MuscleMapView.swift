import SwiftUI

/// Stilisierte Körperfigur (vorne + hinten). Jeder Muskel wird je nach Trainingsmenge eingefärbt.
struct MuscleMapView: View {
    let values: [Muscle: Double]
    let maxValue: Double

    private struct Region {
        let muscle: Muscle?
        let rect: CGRect
        let corner: CGFloat
    }

    // Koordinaten im Raster 200 × 360 (Mitte x = 100).
    private static func mirrored(_ m: Muscle?, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: CGFloat = 10) -> [Region] {
        [Region(muscle: m, rect: CGRect(x: x, y: y, width: w, height: h), corner: c),
         Region(muscle: m, rect: CGRect(x: 200 - x - w, y: y, width: w, height: h), corner: c)]
    }

    private static let silhouette: [Region] = {
        var r: [Region] = []
        r.append(Region(muscle: nil, rect: CGRect(x: 82, y: 4, width: 36, height: 42), corner: 18))   // Kopf
        r.append(Region(muscle: nil, rect: CGRect(x: 90, y: 40, width: 20, height: 16), corner: 6))   // Hals
        r.append(Region(muscle: nil, rect: CGRect(x: 60, y: 54, width: 80, height: 120), corner: 26)) // Rumpf
        r += mirrored(nil, 40, 62, 22, 70, 11)   // Oberarm
        r += mirrored(nil, 34, 128, 18, 66, 9)   // Unterarm
        r.append(Region(muscle: nil, rect: CGRect(x: 64, y: 160, width: 72, height: 30), corner: 14)) // Hüfte
        r += mirrored(nil, 66, 176, 32, 92, 16)  // Oberschenkel
        r += mirrored(nil, 70, 262, 26, 88, 13)  // Unterschenkel
        return r
    }()

    private static let front: [Region] = {
        var r: [Region] = []
        r += mirrored(.trapez, 84, 50, 14, 10, 5)
        r += mirrored(.schulterVorne, 52, 58, 24, 22, 11)
        r += mirrored(.schulterSeite, 42, 64, 12, 26, 6)
        r += mirrored(.brust, 68, 64, 31, 32, 12)
        r += mirrored(.bizeps, 43, 92, 17, 36, 8)
        r += mirrored(.unterarme, 36, 132, 15, 52, 7)
        r.append(Region(muscle: .bauch, rect: CGRect(x: 86, y: 100, width: 28, height: 62), corner: 8))
        r += mirrored(.seitBauch, 70, 102, 14, 50, 7)
        r += mirrored(.abduktoren, 64, 166, 10, 28, 5)
        r += mirrored(.quadrizeps, 70, 184, 24, 78, 12)
        r += mirrored(.adduktoren, 92, 186, 7, 50, 3)
        r += mirrored(.waden, 74, 274, 18, 58, 9)
        return r
    }()

    private static let back: [Region] = {
        var r: [Region] = []
        r.append(Region(muscle: .trapez, rect: CGRect(x: 80, y: 50, width: 40, height: 44), corner: 14))
        r += mirrored(.schulterHinten, 52, 60, 24, 22, 11)
        r += mirrored(.schulterSeite, 42, 64, 12, 26, 6)
        r += mirrored(.obererRuecken, 70, 66, 14, 34, 7)
        r += mirrored(.latissimus, 64, 98, 30, 52, 14)
        r += mirrored(.trizeps, 43, 90, 17, 38, 8)
        r += mirrored(.unterarme, 36, 132, 15, 52, 7)
        r.append(Region(muscle: .untererRuecken, rect: CGRect(x: 86, y: 132, width: 28, height: 30), corner: 8))
        r += mirrored(.gesaess, 68, 164, 31, 36, 15)
        r += mirrored(.beinbizeps, 70, 202, 24, 62, 12)
        r += mirrored(.waden, 72, 270, 22, 56, 11)
        return r
    }()

    var body: some View {
        HStack(spacing: 12) {
            figure(Self.front, label: "VORNE")
            figure(Self.back, label: "HINTEN")
        }
    }

    private func figure(_ regions: [Region], label: String) -> some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                let scale = min(size.width / 200, size.height / 360)
                let dx = (size.width - 200 * scale) / 2
                ctx.translateBy(x: dx, y: 0)
                ctx.scaleBy(x: scale, y: scale)
                for s in Self.silhouette {
                    ctx.fill(Path(roundedRect: s.rect, cornerRadius: s.corner), with: .color(Color.primary.opacity(0.07)))
                }
                for r in regions {
                    guard let m = r.muscle else { continue }
                    ctx.fill(Path(roundedRect: r.rect.insetBy(dx: 1, dy: 1), cornerRadius: r.corner), with: .color(color(for: m)))
                }
            }
            Text(label).font(.app(11, .bold)).tracking(1.2).foregroundStyle(.secondary)
        }
    }

    private func color(for m: Muscle) -> Color {
        let v = values[m] ?? 0
        guard v > 0 else { return Color.primary.opacity(0.13) }
        let t = min(1, v / max(maxValue, 0.01))
        return Theme.accent.opacity(0.25 + 0.75 * t)
    }
}
