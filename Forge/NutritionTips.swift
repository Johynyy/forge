import SwiftUI

/// Kurze, ehrliche Ernährungstipps für Muskelaufbau. Ein Tipp pro Tag plus Tipps, die gerade passen.
enum NutritionTips {
    struct Tip: Hashable {
        var icon: String
        var text: String
    }

    static let daily: [Tip] = [
        Tip(icon: "figure.strengthtraining.traditional", text: "Nach dem Training eine Mahlzeit oder ein Shake mit Eiweiss, z. B. Quark, Poulet oder ein Proteinshake. Noch wichtiger ist aber, dass die Eiweissmenge über den ganzen Tag stimmt."),
        Tip(icon: "chart.pie.fill", text: "Eiweiss auf 3–5 Mahlzeiten verteilen, je etwa 20–40 g. Das nutzt der Körper besser als alles auf einmal."),
        Tip(icon: "flame.fill", text: "Muskeln wachsen nur mit genug Kalorien. Als Hardgainer: lieber etwas mehr essen als zu wenig. Ziel: langsam zunehmen, etwa 0.25–0.5 kg pro Woche."),
        Tip(icon: "drop.fill", text: "Trink über den Tag verteilt. Schon wenig zu wenig Wasser macht dich im Training schwächer."),
        Tip(icon: "moon.zzz.fill", text: "Schlaf ist Teil der Ernährung für deine Muskeln: In deinem Alter sind 8–10 Stunden ideal. Im Schlaf wird repariert und aufgebaut."),
        Tip(icon: "takeoutbag.and.cup.and.straw.fill", text: "Schwer genug zu essen? Kalorienreiche Snacks: eine Handvoll Nüsse (≈ 180 kcal), 2 EL Erdnussbutter (≈ 180 kcal), ein Glas Vollmilch (≈ 130 kcal)."),
        Tip(icon: "sunrise.fill", text: "Frühstück nicht auslassen: Haferflocken mit Milch, Banane und Erdnussbutter bringen schnell 600+ kcal."),
        Tip(icon: "cup.and.saucer.fill", text: "Kalorien trinken ist einfacher als essen: Ein Shake aus Milch, Haferflocken, Banane und Erdnussbutter hat schnell 700 kcal."),
        Tip(icon: "fork.knife", text: "Zu jeder Hauptmahlzeit eine Eiweissquelle: Fleisch, Fisch, Eier, Quark, Skyr, Tofu, Linsen oder Bohnen."),
        Tip(icon: "leaf.fill", text: "Gemüse und Obst nicht vergessen. Sie bringen Vitamine und Ballaststoffe, und du fühlst dich besser."),
        Tip(icon: "bolt.fill", text: "1–3 Stunden vor dem Training etwas mit Kohlenhydraten essen (z. B. Brot, Reis, Banane). Dann hast du mehr Kraft."),
        Tip(icon: "scalemass.fill", text: "Wiege dich morgens nach dem WC, immer gleich. Der Wochenschnitt zählt, nicht ein einzelner Tag."),
        Tip(icon: "exclamationmark.triangle.fill", text: "Supplements sind kein Muss. Ein Proteinshake ist praktisch, aber normales Essen funktioniert genauso gut."),
        Tip(icon: "cart.fill", text: "Günstige Eiweissquellen: Magerquark (250 g ≈ 30 g Eiweiss), Eier (≈ 6 g pro Ei), Thunfisch aus der Dose (≈ 25 g pro Dose), Linsen."),
        Tip(icon: "clock.fill", text: "Lange Pausen ohne Essen vermeiden. Lieber alle 3–4 Stunden etwas essen, so schaffst du dein Kalorienziel leichter."),
        Tip(icon: "bed.double.fill", text: "Vor dem Schlafen Quark oder Skyr ist eine einfache Art, auf dein Eiweiss zu kommen. Quark wird langsam verdaut."),
        Tip(icon: "hand.raised.fill", text: "Fett nicht weglassen: Nüsse, Olivenöl, Eier und Fisch sind wichtig für deine Hormone, auch fürs Muskelwachstum."),
        Tip(icon: "chart.line.uptrend.xyaxis", text: "Nimmst du 2 Wochen lang nicht zu? Dann iss pro Tag etwa 200 kcal mehr, z. B. eine Portion Nüsse zusätzlich."),
        Tip(icon: "exclamationmark.circle.fill", text: "Süssgetränke und Energydrinks bringen Kalorien, aber kein Eiweiss und keine Vitamine. Milch oder ein Shake sind die bessere Wahl."),
        Tip(icon: "list.bullet.clipboard.fill", text: "Plane deine Mahlzeiten für morgen am Abend vorher. Wer plant, isst genug."),
    ]

    /// Tipp des Tages (wechselt jeden Tag, `offset` für „Nächster Tipp“).
    static func tipOfDay(offset: Int = 0) -> Tip {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return daily[((day + offset) % daily.count + daily.count) % daily.count]
    }

    /// Tipps, die gerade zu deinem Tag passen.
    static func situational(trainedToday: Bool, eaten: Macros, goals: NutritionGoals, waterMl: Int, waterGoal: Int) -> [Tip] {
        let hour = Calendar.current.component(.hour, from: Date())
        var tips: [Tip] = []
        if trainedToday {
            tips.append(Tip(icon: "figure.strengthtraining.traditional",
                            text: "Heute trainiert 💪 Iss in den nächsten Stunden etwas mit Eiweiss, z. B. Quark, Poulet, Eier oder einen Proteinshake."))
        }
        let proteinLeft = goals.protein - eaten.protein
        if hour >= 16 && proteinLeft > goals.protein * 0.35 {
            tips.append(Tip(icon: "chart.bar.fill",
                            text: "Dir fehlen heute noch \(Int(proteinLeft)) g Eiweiss. Beispiel: 250 g Magerquark ≈ 30 g, 3 Eier ≈ 18 g."))
        }
        let kcalLeft = goals.kcal - eaten.kcal
        if hour >= 18 && kcalLeft > 800 {
            tips.append(Tip(icon: "flame.fill",
                            text: "Noch \(Fmt.number(kcalLeft)) kcal bis zum Ziel. Schnell und einfach: Shake aus Milch, Haferflocken, Banane und Erdnussbutter (≈ 700 kcal)."))
        }
        if hour >= 15 && waterMl < waterGoal / 2 {
            tips.append(Tip(icon: "drop.fill", text: "Erst \(waterMl) ml getrunken. Stell dir jetzt eine Flasche Wasser hin."))
        }
        return tips
    }
}

/// Karte mit dem Tipp des Tages und passenden Hinweisen.
struct NutritionTipCard: View {
    let situational: [NutritionTips.Tip]
    @State private var offset = 0

    var body: some View {
        let tip = NutritionTips.tipOfDay(offset: offset)
        VStack(alignment: .leading, spacing: 12) {
            if !situational.isEmpty {
                Text("JETZT SINNVOLL").font(.app(12, .bold)).tracking(1.2).foregroundStyle(Theme.accent)
                ForEach(situational, id: \.self) { t in row(t) }
                Divider()
            }
            HStack {
                Text("TIPP DES TAGES").font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                Spacer()
                Button { withAnimation { offset += 1 } } label: {
                    Label("Nächster", systemImage: "arrow.right").font(.app(12, .bold))
                }
                .foregroundStyle(.secondary)
            }
            row(tip).id(offset).transition(.opacity)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func row(_ t: NutritionTips.Tip) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: t.icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 32, height: 32)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(t.text).font(.app(14)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
