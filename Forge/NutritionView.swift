import Charts
import SwiftUI

struct NutritionView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var adding: MealType?
    @State private var editing: FoodEntry?

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        let goals = store.nutritionGoals(healthAverage: health.dailyAverage7)
        let eaten = store.eaten(on: day)
        NavigationStack {
            Page {
                header
                EatenCard(eaten: eaten, goals: goals)
                MealsCard(day: day, add: { adding = $0 }, edit: { editing = $0 })
                WaterCard(day: day)
                if isToday {
                    TipCard(situational: NutritionTips.situational(
                        trainedToday: store.trainedToday, eaten: eaten, goals: goals,
                        waterMl: store.waterMl(on: day), waterGoal: store.settings.waterGoal))
                    EnergyCard(eaten: eaten)
                }
                WeightHint()
                GoalCard(goals: goals)
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Button { adding = .forNow } label: { Label("Essen eintragen", systemImage: "plus") }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, Space.page).padding(.vertical, 8)
                    .background(Theme.background.opacity(0.94))
            }
            .onAppear {
                health.refresh()
                if DemoData.wants("demoAddFood") { adding = .mittag }
                if DemoData.wants("demoEditFood") { editing = store.foods(on: day).first }
            }
            .sheet(item: $adding) { AddFoodView(day: day, meal: $0) }
            .sheet(item: $editing) { AddFoodView(day: $0.date, meal: $0.meal, existing: $0) }
        }
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isToday ? "Heute" : Fmt.longDayFormatter.string(from: day)).font(.app(15, .medium)).foregroundStyle(Theme.secondary)
                Text("Ernährung").font(.display(36)).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            IconButton(icon: "chevron.left", label: "Voriger Tag") { shift(-1) }
            IconButton(icon: "chevron.right", label: "Nächster Tag") { shift(1) }
                .disabled(isToday).opacity(isToday ? 0.35 : 1)
        }
        .padding(.top, 8).padding(.bottom, 4)
    }

    private func shift(_ days: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: days, to: day) { day = Calendar.current.startOfDay(for: d) }
    }
}

// MARK: - Karten

/// Gegessen im Verhältnis zum Ziel.
private struct EatenCard: View {
    let eaten: Macros
    let goals: NutritionGoals

    var body: some View {
        let left = goals.kcal - eaten.kcal
        Card(spacing: 18) {
            HStack(spacing: 20) {
                GoalRing(value: eaten.kcal, goal: goals.kcal, lineWidth: 14) {
                    Text("\(Int((goals.kcal > 0 ? eaten.kcal / goals.kcal : 0) * 100)) %").font(.display(26))
                }
                .frame(width: 124, height: 124)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Fmt.number(eaten.kcal)).font(.display(44)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("von \(Fmt.number(goals.kcal)) kcal").font(.app(15)).foregroundStyle(Theme.secondary)
                    Text(left > 0 ? "Noch \(Fmt.number(left)) kcal" : "Ziel erreicht")
                        .font(.app(16, .semibold)).foregroundStyle(left > 0 ? .primary : Theme.accentText)
                }
            }
            .accessibilityElement(children: .combine)
            VStack(spacing: 12) {
                MacroBar(label: "Eiweiss", value: eaten.protein, goal: goals.protein, color: Theme.protein)
                MacroBar(label: "Kohlenhydrate", value: eaten.carbs, goal: goals.carbs, color: Theme.carbs)
                MacroBar(label: "Fett", value: eaten.fat, goal: goals.fat, color: Theme.fat)
            }
        }
    }
}

private struct MealsCard: View {
    @EnvironmentObject private var store: AppStore
    let day: Date
    let add: (MealType) -> Void
    let edit: (FoodEntry) -> Void

    var body: some View {
        let foods = store.foods(on: day)
        Card(spacing: 4) {
            ForEach(MealType.allCases) { meal in
                let entries = foods.filter { $0.meal == meal }
                let kcal = entries.reduce(0) { $0 + $1.macros.kcal }
                HStack(spacing: 12) {
                    Image(systemName: meal.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.secondary)
                        .frame(width: 24).accessibilityHidden(true)
                    Text(meal.name).font(.app(17, .semibold))
                    Spacer(minLength: 8)
                    if kcal > 0 { Text("\(Fmt.number(kcal)) kcal").font(.app(15)).monospacedDigit().foregroundStyle(Theme.secondary) }
                    IconButton(icon: "plus", label: "\(meal.name) eintragen") { add(meal) }
                }
                ForEach(entries) { e in
                    Button { edit(e) } label: { row(e) }.buttonStyle(RowButtonStyle())
                }
                if meal != MealType.allCases.last { Divider().overlay(Theme.line).padding(.vertical, 4) }
            }
        }
    }

    private func row(_ e: FoodEntry) -> some View {
        let m = e.macros
        return HStack(spacing: 12) {
            if let img = FoodPhotos.thumbnail(e.photo) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(.app(16)).lineLimit(1)
                Text("\(Int(m.protein.rounded())) g Eiweiss · \(Int(m.carbs.rounded())) g Kohlenh. · \(Int(m.fat.rounded())) g Fett")
                    .font(.app(13)).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            Text(Fmt.number(m.kcal)).font(.app(16, .semibold)).monospacedDigit()
            Chevron()
        }
        .padding(.leading, e.photo == nil ? 36 : 0)
        .frame(minHeight: 48)
    }
}

private struct WaterCard: View {
    @EnvironmentObject private var store: AppStore
    let day: Date

    var body: some View {
        let ml = store.waterMl(on: day)
        let goal = store.settings.waterGoal
        Card {
            HStack(spacing: 10) {
                Stat(value: Fmt.weight(Double(ml) / 1000), unit: "L", label: "Wasser, Ziel \(Fmt.weight(Double(goal) / 1000)) L", size: 32)
                IconButton(icon: "minus", label: "Ein Glas weniger", size: 48) { store.addWater(-250, on: day) }
                    .disabled(ml == 0).opacity(ml == 0 ? 0.4 : 1)
                Button { store.addWater(250, on: day) } label: { Label("Glas", systemImage: "plus") }
                    .buttonStyle(SecondaryButtonStyle()).frame(width: 104)
            }
            ProgressTrack(value: Double(ml) / Double(max(goal, 1)), color: Theme.fat)
        }
        .sensoryFeedback(.increase, trigger: ml)
    }
}

/// Verbrauch aus Apple Health und Bilanz.
private struct EnergyCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var health: HealthManager
    let eaten: Macros

    var body: some View {
        let balance = eaten.kcal - health.totalToday
        Card(spacing: 14) {
            CardTitle(text: "Verbraucht heute")
            HStack {
                Stat(value: Fmt.number(health.totalToday), unit: "kcal", label: "bisher insgesamt", size: 32)
                Stat(value: (balance >= 0 ? "+" : "−") + Fmt.number(abs(balance)), unit: "kcal", label: "gegessen minus verbraucht", size: 32)
            }
            if !health.lastDays.isEmpty {
                Chart(health.lastDays, id: \.date) { d in
                    BarMark(x: .value("Tag", d.date, unit: .day), y: .value("kcal", d.resting), width: .ratio(0.62))
                        .foregroundStyle(Theme.secondary.opacity(0.45))
                    BarMark(x: .value("Tag", d.date, unit: .day), y: .value("kcal", d.active), width: .ratio(0.62))
                        .foregroundStyle(Theme.accent)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: Date.FormatStyle(locale: Fmt.locale).weekday(.abbreviated), centered: true)
                    }
                }
                .chartYAxis { quietAxis }
                .frame(height: 140)
            }
            legend(Theme.accent, "Bewegung", health.activeToday)
            legend(Theme.secondary.opacity(0.45), "Grundumsatz (im Ruhezustand)", health.restingToday)
            if let avg = health.dailyAverage7 { ValueRow(label: "Schnitt der letzten 7 Tage", value: "\(Fmt.number(avg)) kcal") }
            Text(balance >= Double(store.settings.surplus)
                 ? "Du bist im Plus. So haben deine Muskeln Energie zum Wachsen."
                 : "Für den Muskelaufbau solltest du am Abend etwa \(store.settings.surplus) kcal im Plus sein. Der Verbrauch steigt heute noch.")
                .font(.app(14)).foregroundStyle(Theme.secondary)
        }
    }

    private func legend(_ color: Color, _ label: String, _ value: Double) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12).accessibilityHidden(true)
            ValueRow(label: label, value: "\(Fmt.number(value)) kcal")
        }
    }
}

/// Prüft anhand des Körpergewichts, ob das Kalorienziel passt.
private struct WeightHint: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if let change = store.weeklyWeightChange {
            if change < 0.15 {
                Notice(icon: "arrow.up.right", title: "Du nimmst langsam zu",
                       text: "\(Fmt.signed(change)) kg pro Woche. Für den Muskelaufbau sind etwa +0.25 bis +0.5 kg ideal. Iss etwas mehr.") {
                    Button("Tagesziel um 150 kcal erhöhen") { store.settings.surplus = min(1200, store.settings.surplus + 150) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            } else if change > 0.6 {
                Notice(icon: "arrow.up", title: "Du nimmst schnell zu",
                       text: "\(Fmt.signed(change)) kg pro Woche. Über +0.5 kg wird oft mehr Fett als Muskel aufgebaut.") {
                    Button("Tagesziel um 100 kcal senken") { store.settings.surplus = max(0, store.settings.surplus - 100) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        } else if store.latestWeight == nil {
            Notice(icon: "scalemass", title: "Wiege dich 1 bis 2 Mal pro Woche",
                   text: "Trag dein Gewicht im Profil ein. Dann prüft FORGE, ob du genug isst.")
        }
    }
}

private struct GoalCard: View {
    @EnvironmentObject private var store: AppStore
    let goals: NutritionGoals

    var body: some View {
        Card {
            CardTitle(text: "So entsteht dein Ziel")
            ValueRow(label: "Verbrauch pro Tag", value: "\(Fmt.number(goals.maintenance)) kcal")
            ValueRow(label: "Extra zum Aufbauen", value: "+\(Int(goals.surplus)) kcal")
            ValueRow(label: "Tagesziel", value: "\(Fmt.number(goals.kcal)) kcal", tint: Theme.accentText)
            ValueRow(label: "Eiweiss (2 g pro kg)", value: "\(Int(goals.protein)) g")
            Text("Grundlage: \(goals.source).").font(.app(14)).foregroundStyle(Theme.secondary)
            Divider().overlay(Theme.line)
            Stepper("Extra: \(store.settings.surplus) kcal", value: $store.settings.surplus, in: 0...1200, step: 50).font(.app(16))
        }
    }
}

/// Tipps, die gerade passen, sonst der Tipp des Tages.
private struct TipCard: View {
    let situational: [NutritionTips.Tip]
    @State private var offset = 0

    var body: some View {
        Card {
            HStack {
                Text(situational.isEmpty ? "Tipp des Tages" : "Jetzt sinnvoll").font(.app(17, .semibold))
                Spacer()
                if situational.isEmpty {
                    Button("Nächster") { withAnimation { offset += 1 } }.font(.app(15, .semibold)).frame(minHeight: 44)
                }
            }
            if situational.isEmpty {
                row(NutritionTips.tipOfDay(offset: offset)).id(offset).transition(.opacity)
            } else {
                ForEach(situational, id: \.self) { row($0) }
            }
        }
    }

    private func row(_ tip: NutritionTips.Tip) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: tip.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.accentText)
                .frame(width: 24).padding(.top, 1).accessibilityHidden(true)
            Text(tip.text).font(.app(15)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
