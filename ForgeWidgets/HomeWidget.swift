import WidgetKit
import SwiftUI

/// Homescreen- und Sperrbildschirm-Widget: nächstes Training und diese Woche.
struct HomeEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct HomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> HomeEntry { HomeEntry(date: Date(), snapshot: .example) }

    func getSnapshot(in context: Context, completion: @escaping (HomeEntry) -> Void) {
        completion(HomeEntry(date: Date(), snapshot: SharedSnapshotStore.load() ?? .example))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HomeEntry>) -> Void) {
        let entry = HomeEntry(date: Date(), snapshot: SharedSnapshotStore.load())
        // Um Mitternacht neu, damit „heute“ und die Woche stimmen. Die App lädt zusätzlich nach jedem Training neu.
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(midnight)))
    }
}

private enum WColors {
    static let lime = Color(red: 0.80, green: 1.0, blue: 0.16)
    static let plans: [Color] = [lime, Color(red: 0.66, green: 0.45, blue: 1.0), Color(red: 1.0, green: 0.55, blue: 0.17),
                                 Color(red: 0.16, green: 0.85, blue: 0.80), Color(red: 1.0, green: 0.36, blue: 0.55)]
    static let onPlans: [Color] = [.black, .white, .black, .black, .white]
    static func plan(_ i: Int) -> Color { plans[((i % plans.count) + plans.count) % plans.count] }
    static func onPlan(_ i: Int) -> Color { onPlans[((i % onPlans.count) + onPlans.count) % onPlans.count] }
}

/// Montag bis Sonntag der aktuellen Woche: trainiert? geplant?
private func weekDays(_ s: WidgetSnapshot) -> [(letter: String, date: Date, trained: Bool, planned: Bool, today: Bool)] {
    var cal = Calendar(identifier: .gregorian)
    cal.firstWeekday = 2
    let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? cal.startOfDay(for: Date())
    let letters = ["M", "D", "M", "D", "F", "S", "S"]
    return (0..<7).map { i in
        let d = cal.date(byAdding: .day, value: i, to: start) ?? start
        let trained = s.trainingDates.contains { cal.isDate($0, inSameDayAs: d) }
        let planned = s.plannedWeekdays.contains(cal.component(.weekday, from: d))
        return (letters[i], d, trained, planned, cal.isDateInToday(d))
    }
}

struct HomeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HomeEntry

    var body: some View {
        if let s = entry.snapshot {
            switch family {
            case .accessoryRectangular: rectangular(s)
            case .systemMedium: medium(s)
            default: small(s)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("FORGE").font(.system(size: 14, weight: .heavy).italic()).foregroundStyle(WColors.lime)
                Text("Öffne die App einmal, dann erscheint hier dein nächstes Training.")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    private func small(_ s: WidgetSnapshot) -> some View {
        let done = weekDays(s).filter(\.trained).count
        return VStack(alignment: .leading, spacing: 6) {
            Text(s.deload ? "LOCKERE WOCHE" : "NÄCHSTES").font(.system(size: 10, weight: .heavy)).tracking(1)
                .foregroundStyle(.secondary)
            Text(s.nextPlan).font(.system(size: 19, weight: .heavy).italic()).lineLimit(2).minimumScaleFactor(0.7)
            Text("\(s.exercises) Übungen · \(s.sets) Sätze").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            HStack(spacing: 3) {
                ForEach(Array(weekDays(s).enumerated()), id: \.offset) { _, d in dot(d, size: 14, planIndex: s.planIndex) }
            }
            Text("\(done)/\(max(s.plannedWeekdays.count, done)) diese Woche").font(.system(size: 11, weight: .bold))
        }
    }

    private func medium(_ s: WidgetSnapshot) -> some View {
        let days = weekDays(s)
        let done = days.filter(\.trained).count
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(s.deload ? "LOCKERE WOCHE" : "NÄCHSTES TRAINING").font(.system(size: 10, weight: .heavy)).tracking(1)
                    .foregroundStyle(.secondary)
                Text(s.nextPlan).font(.system(size: 22, weight: .heavy).italic()).lineLimit(2).minimumScaleFactor(0.7)
                Text("\(s.exercises) Übungen · \(s.sets) Sätze").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Label("\(s.streakWeeks) Wochen am Stück", systemImage: "flame.fill").font(.system(size: 12, weight: .bold))
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 8) {
                Text("\(done)/\(max(s.plannedWeekdays.count, done))").font(.system(size: 30, weight: .heavy).italic())
                Text("diese Woche").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                        VStack(spacing: 3) {
                            Text(d.letter).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                            dot(d, size: 16, planIndex: s.planIndex)
                        }
                    }
                }
            }
        }
    }

    private func rectangular(_ s: WidgetSnapshot) -> some View {
        let done = weekDays(s).filter(\.trained).count
        return VStack(alignment: .leading, spacing: 2) {
            Text("FORGE · \(done)/\(max(s.plannedWeekdays.count, done)) Woche").font(.system(size: 12, weight: .bold))
            Text(s.nextPlan).font(.system(size: 16, weight: .heavy)).lineLimit(1)
            Text("\(s.exercises) Übungen · \(s.sets) Sätze").font(.system(size: 12))
        }
    }

    @ViewBuilder
    private func dot(_ d: (letter: String, date: Date, trained: Bool, planned: Bool, today: Bool), size: CGFloat, planIndex: Int) -> some View {
        ZStack {
            if d.trained {
                Circle().fill(WColors.lime)
                Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .black)).foregroundStyle(.black)
            } else if d.planned {
                Circle().stroke(WColors.lime, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
            } else {
                Circle().fill(Color.primary.opacity(0.1))
            }
            if d.today && !d.trained { Circle().stroke(Color.primary, lineWidth: 1.5) }
        }
        .frame(width: size, height: size)
    }
}

struct HomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ForgeHome", provider: HomeProvider()) { entry in
            HomeWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
                .widgetURL(URL(string: "forge://heute"))
        }
        .configurationDisplayName("FORGE")
        .description("Dein nächstes Training und diese Woche.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
