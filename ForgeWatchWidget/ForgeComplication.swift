import WidgetKit
import SwiftUI

/// Komplikation fürs Zifferblatt: öffnet FORGE mit einem Tipp.
struct LauncherEntry: TimelineEntry {
    let date: Date
}

struct LauncherProvider: TimelineProvider {
    func placeholder(in context: Context) -> LauncherEntry { LauncherEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (LauncherEntry) -> Void) {
        completion(LauncherEntry(date: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LauncherEntry>) -> Void) {
        completion(Timeline(entries: [LauncherEntry(date: Date())], policy: .never))
    }
}

struct LauncherView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LauncherEntry
    private let lime = Color(red: 0.78, green: 0.98, blue: 0.20)

    var body: some View {
        switch family {
        case .accessoryRectangular:
            HStack(spacing: 8) {
                logo.font(.system(size: 30, weight: .black).width(.condensed))
                VStack(alignment: .leading, spacing: 0) {
                    Text("FORGE").font(.headline).widgetAccentable()
                    Text("Training starten").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        case .accessoryInline:
            Text("FORGE · Training")
        case .accessoryCorner:
            Image(systemName: "dumbbell.fill")
                .font(.system(size: 20, weight: .bold))
                .widgetAccentable()
                .widgetLabel("FORGE")
        default:
            ZStack {
                AccessoryWidgetBackground()
                logo.font(.system(size: 24, weight: .black).width(.condensed))
            }
        }
    }

    private var logo: some View {
        Text("F").foregroundStyle(lime).widgetAccentable()
    }
}

@main
struct ForgeComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ForgeLauncher", provider: LauncherProvider()) { entry in
            LauncherView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("FORGE")
        .description("Training mit einem Tipp starten.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}
