import ActivityKit
import WidgetKit
import SwiftUI

@main
struct ForgeWidgetsBundle: WidgetBundle {
    var body: some Widget {
        RestLiveActivityWidget()
        HomeWidget()
    }
}

/// Pause auf dem Sperrbildschirm: Countdown, Fortschrittsbalken, nächste Übung.
struct RestLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            let s = context.state
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(context.isStale ? "Pause vorbei" : "Pause").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                        if context.isStale {
                            Text("Weiter").font(.system(size: 44, weight: .heavy).width(.condensed)).foregroundStyle(WColors.lime)
                        } else {
                            Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                                .font(.system(size: 48, weight: .heavy).width(.condensed)).monospacedDigit()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Als Nächstes").font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                        Text(s.nextExercise).font(.system(size: 16, weight: .semibold)).lineLimit(2).multilineTextAlignment(.trailing)
                        Text(s.nextSet).font(.system(size: 22, weight: .heavy).width(.condensed)).foregroundStyle(WColors.lime)
                    }
                }
                ProgressView(timerInterval: s.startDate...s.endDate, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(WColors.lime)
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(Color(red: 0.035, green: 0.043, blue: 0.035).opacity(0.92))
            .activitySystemActionForegroundColor(WColors.lime)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Pause").font(.system(size: 15, weight: .semibold)).foregroundStyle(WColors.lime)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                        .font(.system(size: 24, weight: .heavy).width(.condensed)).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Als Nächstes: \(s.nextExercise), \(s.nextSet)").font(.system(size: 14)).lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(WColors.lime)
            } compactTrailing: {
                Text(timerInterval: s.startDate...s.endDate, countsDown: true).monospacedDigit().frame(width: 44)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(WColors.lime)
            }
        }
    }
}
