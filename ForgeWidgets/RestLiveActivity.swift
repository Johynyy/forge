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
    private let lime = Color(red: 0.80, green: 1.0, blue: 0.16)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            let s = context.state
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.isStale ? "PAUSE VORBEI" : "PAUSE")
                            .font(.system(size: 12, weight: .heavy)).tracking(1.5)
                            .foregroundStyle(lime)
                        if context.isStale {
                            Text("Los geht's!").font(.system(size: 34, weight: .heavy).italic())
                        } else {
                            Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                                .font(.system(size: 40, weight: .heavy).italic())
                                .monospacedDigit()
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ALS NÄCHSTES").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                        Text(s.nextExercise).font(.system(size: 15, weight: .bold)).lineLimit(1)
                        Text(s.nextSet).font(.system(size: 13)).foregroundStyle(.white.opacity(0.75))
                    }
                }
                ProgressView(timerInterval: s.startDate...s.endDate, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(lime)
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(lime)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("PAUSE").font(.system(size: 12, weight: .heavy)).foregroundStyle(lime)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                        .font(.system(size: 22, weight: .heavy)).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Als Nächstes: \(s.nextExercise) · \(s.nextSet)").font(.system(size: 13)).lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(lime)
            } compactTrailing: {
                Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                    .monospacedDigit().frame(width: 44)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(lime)
            }
        }
    }
}
