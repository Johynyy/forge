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

/// Gleiche Farben wie `Theme` in der App (die Erweiterung hat keinen Zugriff darauf).
enum WColors {
    static let lime = Color(red: 0.78, green: 0.98, blue: 0.20)
    static let onLime = Color(red: 0.05, green: 0.08, blue: 0.02)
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
                Text("FORGE").font(.system(size: 20, weight: .heavy).width(.condensed))
                Text("Öffne die App einmal, dann erscheint hier dein nächstes Training.").font(.system(size: 13))
            }
        }
    }

    private func next(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(s.letter).font(.system(size: 30, weight: .black).width(.condensed)).foregroundStyle(WColors.onLime)
                .frame(width: 48, height: 48)
                .background(WColors.lime, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(s.deload ? "Lockere Woche" : "Nächstes Training").font(.system(size: 12)).foregroundStyle(.secondary)
                Text(s.nextPlan).font(.system(size: 22, weight: .heavy).width(.condensed)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }

    private func weekCount(_ s: WidgetSnapshot) -> String {
        let done = weekDays(s).filter(\.trained).count
        return "\(done)/\(max(s.plannedWeekdays.count, done))"
    }

    private func small(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            next(s)
            Spacer(minLength: 6)
            HStack(spacing: 4) { ForEach(Array(weekDays(s).enumerated()), id: \.offset) { _, d in dot(d, size: 14) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func medium(_ s: WidgetSnapshot) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                next(s)
                Spacer(minLength: 0)
                Text("\(s.exercises) Übungen, \(s.sets) Sätze").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(weekCount(s)).font(.system(size: 40, weight: .heavy).width(.condensed)).monospacedDigit()
                Text("diese Woche").font(.system(size: 13)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    ForEach(Array(weekDays(s).enumerated()), id: \.offset) { _, d in
                        VStack(spacing: 4) {
                            Text(d.letter).font(.system(size: 11, weight: d.today ? .bold : .regular)).foregroundStyle(d.today ? .primary : .secondary)
                            dot(d, size: 18)
                        }
                    }
                }
            }
        }
    }

    private func rectangular(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(s.deload ? "Lockere Woche" : "Nächstes Training").font(.system(size: 12))
            Text(s.nextPlan).font(.system(size: 20, weight: .heavy).width(.condensed)).lineLimit(1).widgetAccentable()
            Text("\(weekCount(s)) diese Woche").font(.system(size: 12))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Voll = trainiert, Rand = geplant.
    private func dot(_ d: (letter: String, date: Date, trained: Bool, planned: Bool, today: Bool), size: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        return ZStack {
            shape.fill(d.trained ? WColors.lime : Color.primary.opacity(d.planned ? 0.14 : 0.06))
            if d.trained { Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .black)).foregroundStyle(WColors.onLime) }
            if d.planned && !d.trained { shape.strokeBorder(Color.primary.opacity(d.today ? 0.9 : 0.35), lineWidth: 1.5) }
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
