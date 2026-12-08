import SwiftUI
import Charts

struct NutritionView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var adding: MealType?
    @State private var editing: FoodEntry?

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        let goals = store.nutritionGoals(healthAverage: health.dailyAverage7)
        let eaten = store.eaten(on: day)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if isToday { burnedCard }

                    // Hauptkarte: gegessen vs. Ziel
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 20) {
                            ZStack {
                                GoalRing(value: eaten.kcal, goal: goals.kcal, lineWidth: 16)
                                VStack(spacing: 0) {
                                    Text("\(Int((goals.kcal > 0 ? eaten.kcal / goals.kcal : 0) * 100)) %")
                                        .font(.app(22, .heavy, italic: true))
                                    Text("vom Ziel").font(.app(11)).foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 124, height: 124)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("GEGESSEN").font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                                Text(Fmt.number(eaten.kcal)).font(.app(40, .heavy, italic: true)).monospacedDigit()
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                Text("von \(Fmt.number(goals.kcal)) kcal").font(.app(14, .bold)).foregroundStyle(.secondary)
                                let left = goals.kcal - eaten.kcal
                                Text(left > 0 ? "Noch \(Fmt.number(left)) kcal" : "Ziel erreicht 💪")
                                    .font(.app(13, .bold))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .foregroundStyle(left > 0 ? .primary : Theme.onAccent)
                                    .background(left > 0 ? Color.primary.opacity(0.08) : Theme.accent, in: Capsule())
                            }
                        }
                        VStack(spacing: 12) {
                            MacroBar(label: "Eiweiss", value: eaten.protein, goal: goals.protein, color: Theme.protein)
                            MacroBar(label: "Kohlenhydrate", value: eaten.carbs, goal: goals.carbs, color: Theme.carbs)
                            MacroBar(label: "Fett", value: eaten.fat, goal: goals.fat, color: Theme.fat)
                        }
                    }
                    .padding(20)
                    .background(GlowBackground(color: Theme.accent))

                    Button { adding = MealType.forNow } label: {
                        Label("Essen eintragen", systemImage: "plus")
                    }
                    .buttonStyle(AccentButtonStyle())

                    if isToday {
                        NutritionTipCard(situational: NutritionTips.situational(
                            trainedToday: store.logs.contains { Calendar.current.isDateInToday($0.start) },
                            eaten: eaten, goals: goals,
                            waterMl: store.waterMl(on: day), waterGoal: store.settings.waterGoal))
                        balanceCard(eaten: eaten, goals: goals)
                    }

                    if let hint = weightHint(goals: goals) { hint }

                    ForEach(MealType.allCases) { meal in
                        mealCard(meal)
                    }

                    waterCard

                    goalInfo(goals)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .onAppear { health.refresh() }
            .sheet(item: $adding) { meal in
                AddFoodView(day: day, meal: meal)
            }
            .sheet(item: $editing) { entry in
                AddFoodView(day: entry.date, meal: entry.meal, existing: entry)
            }
        }
    }

    // MARK: Verbrannt (aus Apple Health)

    private var burnedCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("VERBRANNT HEUTE").font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "flame.fill").foregroundStyle(Theme.protein)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Fmt.number(health.totalToday)).font(.app(48, .heavy, italic: true)).monospacedDigit()
                Text("kcal").font(.app(16, .bold)).foregroundStyle(.secondary)
            }
            HStack(spacing: 0) {
                burnStat(Theme.protein, "Aktiv (Bewegung)", health.activeToday)
                burnStat(Color.primary.opacity(0.4), "Grundumsatz", health.restingToday)
            }
            if !health.lastDays.isEmpty {
                Chart {
                    ForEach(health.lastDays, id: \.date) { d in
                        BarMark(x: .value("Tag", d.date, unit: .day), y: .value("kcal", d.resting))
                            .foregroundStyle(Color.primary.opacity(0.25))
                        BarMark(x: .value("Tag", d.date, unit: .day), y: .value("kcal", d.active))
                            .foregroundStyle(Theme.protein)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow))
                    }
                }
                .frame(height: 130)
                if let avg = health.dailyAverage7 {
                    Text("Ø letzte 7 Tage: \(Fmt.number(avg)) kcal pro Tag").font(.app(13)).foregroundStyle(.secondary)
                }
            }
            Text("Misst deine Apple Watch den ganzen Tag und schreibt es in Apple Health, auch ohne FORGE auf der Uhr.")
                .font(.app(11)).foregroundStyle(.secondary)
        }
        .padding(20)
        .background(GlowBackground(color: Theme.protein))
    }

    private func burnStat(_ color: Color, _ label: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.app(12)).foregroundStyle(.secondary)
            }
            Text("\(Fmt.number(v)) kcal").font(.app(17, .bold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Kopf mit Tageswechsel

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isToday ? "HEUTE" : Fmt.dayFormatter.string(from: day).uppercased())
                    .font(.app(13, .bold)).tracking(1.2).foregroundStyle(.secondary)
                HeadlineText(text: "Ernährung", size: 36)
            }
            Spacer()
            HStack(spacing: 8) {
                dayButton("chevron.left") { shift(-1) }
                dayButton("chevron.right") { shift(1) }.disabled(isToday).opacity(isToday ? 0.3 : 1)
            }
            .padding(.bottom, 6)
        }
    }

    private func dayButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold))
                .frame(width: 38, height: 38)
                .cardStyle(radius: 19)
        }
        .buttonStyle(.plain)
    }

    private func shift(_ days: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: days, to: day) { day = Calendar.current.startOfDay(for: d) }
    }

    // MARK: Bilanz

    private func balanceCard(eaten: Macros, goals: NutritionGoals) -> some View {
        let burned = health.totalToday
        let balance = eaten.kcal - burned
        return Card {
            SectionTitle(text: "Bilanz heute")
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(balance >= 0 ? "+" : "−")\(Fmt.number(abs(balance)))")
                    .font(.app(36, .heavy, italic: true)).monospacedDigit()
                    .foregroundStyle(balance >= 0 ? Theme.accent : .primary)
                Text("kcal").font(.app(15, .bold)).foregroundStyle(.secondary)
            }
            HStack(spacing: 0) {
                stat("Gegessen", eaten.kcal)
                Text("−").font(.app(18, .bold)).foregroundStyle(.secondary).frame(width: 24)
                stat("Verbraucht bisher", burned)
            }
            Text(balance >= Double(store.settings.surplus)
                 ? "Stark! Du bist im Überschuss. So wachsen Muskeln."
                 : "Für Muskelaufbau solltest du am Tagesende etwa +\(store.settings.surplus) kcal im Plus sein. Der Verbrauch steigt im Laufe des Tages noch.")
                .font(.app(13)).foregroundStyle(.secondary)
        }
    }

    private func stat(_ label: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.app(12)).foregroundStyle(.secondary)
            Text("\(Fmt.number(v)) kcal").font(.app(16, .bold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Gewichtstrend (Hardgainer-Hilfe)

    private func weightHint(goals: NutritionGoals) -> AnyView? {
        guard let change = store.weeklyWeightChange else {
            if store.latestWeight == nil {
                return AnyView(Card {
                    Label("Wiege dich 1–2× pro Woche", systemImage: "scalemass.fill").font(.app(15, .bold))
                    Text("Dann prüft FORGE, ob du genug isst, und passt dein Ziel an. Eintragen unter Profil.")
                        .font(.app(13)).foregroundStyle(.secondary)
                })
            }
            return nil
        }
        if change < 0.15 {
            return AnyView(Card {
                Label("Du nimmst zu langsam zu", systemImage: "arrow.up.right.circle.fill").font(.app(15, .bold))
                Text("In den letzten Wochen: \(change >= 0 ? "+" : "")\(String(format: "%.2f", change)) kg pro Woche. Ziel für Muskelaufbau: +0.25 bis +0.5 kg. Typisch für Hardgainer: Iss etwas mehr.")
                    .font(.app(13)).foregroundStyle(.secondary)
                Button("Ziel um 150 kcal erhöhen") { store.settings.surplus += 150 }
                    .buttonStyle(AccentButtonStyle(compact: true))
            })
        }
        if change > 0.6 {
            return AnyView(Card {
                Label("Du nimmst sehr schnell zu", systemImage: "info.circle.fill").font(.app(15, .bold))
                Text("+\(String(format: "%.2f", change)) kg pro Woche. Über +0.5 kg wird oft mehr Fett als Muskel aufgebaut.")
                    .font(.app(13)).foregroundStyle(.secondary)
                Button("Ziel um 100 kcal senken") { store.settings.surplus = max(0, store.settings.surplus - 100) }
                    .buttonStyle(OutlineButtonStyle())
            })
        }
        return nil
    }

    // MARK: Mahlzeiten

    private func mealCard(_ meal: MealType) -> some View {
        let entries = store.foods(on: day).filter { $0.meal == meal }
        let kcal = entries.reduce(0) { $0 + $1.macros.kcal }
        return Card {
            HStack {
                Image(systemName: meal.icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 32, height: 32)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(meal.name).font(.app(17, .bold))
                Spacer()
                if kcal > 0 { Text("\(Fmt.number(kcal)) kcal").font(.app(15, .bold)).monospacedDigit() }
                Button { adding = meal } label: {
                    Image(systemName: "plus").font(.system(size: 14, weight: .bold))
                        .frame(width: 32, height: 32)
                        .background(Color.primary.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
            }
            ForEach(entries) { e in
                Button { editing = e } label: { entryRow(e) }.buttonStyle(.plain)
            }
        }
    }

    private func entryRow(_ e: FoodEntry) -> some View {
        HStack(spacing: 12) {
            if let img = FoodPhotos.load(e.photo) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                Image(systemName: "fork.knife").font(.system(size: 16, weight: .bold)).foregroundStyle(.secondary)
                    .frame(width: 48, height: 48)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(e.title).font(.app(15, .bold)).lineLimit(1)
                HStack(spacing: 8) {
                    dot(Theme.protein, e.macros.protein)
                    dot(Theme.carbs, e.macros.carbs)
                    dot(Theme.fat, e.macros.fat)
                }
            }
            Spacer()
            Text("\(Fmt.number(e.macros.kcal))").font(.app(16, .bold)).monospacedDigit()
        }
        .padding(.top, 4)
        .contentShape(Rectangle())
    }

    private func dot(_ color: Color, _ g: Double) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(Int(g.rounded())) g").font(.app(12)).foregroundStyle(.secondary)
        }
    }

    // MARK: Wasser

    private var waterCard: some View {
        let ml = store.waterMl(on: day)
        let goal = store.settings.waterGoal
        return Card {
            HStack {
                SectionTitle(text: "Wasser", trailing: "Ziel \(String(format: "%.1f", Double(goal) / 1000)) L")
            }
            HStack(alignment: .center, spacing: 14) {
                Text(String(format: "%.2f L", Double(ml) / 1000))
                    .font(.app(28, .heavy, italic: true)).monospacedDigit()
                Spacer()
                Button { store.addWater(-250, on: day) } label: {
                    Image(systemName: "minus").font(.system(size: 15, weight: .bold)).frame(width: 40, height: 40)
                        .background(Color.primary.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(ml == 0)
                Button { store.addWater(250, on: day) } label: {
                    Label("Glas", systemImage: "drop.fill").font(.app(15, .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 16).frame(height: 40)
                        .background(Theme.carbs, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.carbs.opacity(0.15))
                    Capsule().fill(Theme.carbs).frame(width: geo.size.width * min(1, Double(ml) / Double(max(goal, 1))))
                }
            }
            .frame(height: 8)
        }
    }

    // MARK: Erklärung des Ziels

    private func goalInfo(_ g: NutritionGoals) -> some View {
        Card {
            SectionTitle(text: "So ist dein Ziel berechnet")
            infoRow("Erhaltungsbedarf", "\(Fmt.number(g.maintenance)) kcal")
            Text(g.source).font(.app(12)).foregroundStyle(.secondary)
            infoRow("+ Überschuss für Muskelaufbau", "\(Int(g.surplus)) kcal")
            Divider()
            infoRow("Tagesziel", "\(Fmt.number(g.kcal)) kcal")
            infoRow("Eiweiss (2 g pro kg)", "\(Int(g.protein)) g")
            Stepper("Überschuss: \(store.settings.surplus) kcal", value: $store.settings.surplus, in: 0...1200, step: 50)
                .font(.app(14))
            Text("Warum? Muskeln brauchen Baumaterial (Eiweiss) und Energie. Ohne Überschuss wächst ein Hardgainer kaum, egal wie gut er trainiert.")
                .font(.app(12)).foregroundStyle(.secondary)
        }
    }

    private func infoRow(_ l: String, _ v: String) -> some View {
        HStack { Text(l).font(.app(14)); Spacer(); Text(v).font(.app(14, .bold)).monospacedDigit() }
    }
}
