import Foundation
import ActivityKit

/// Startet, aktualisiert und beendet die Pause auf dem Sperrbildschirm.
enum RestActivityController {
    static func start(end: Date, plan: String, nextExercise: String, nextSet: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, end > Date() else { return }
        let state = RestActivityAttributes.ContentState(endDate: end, startDate: Date(),
                                                        nextExercise: nextExercise, nextSet: nextSet)
        let content = ActivityContent(state: state, staleDate: end)
        if let running = Activity<RestActivityAttributes>.activities.first {
            Task { await running.update(content) }
        } else {
            _ = try? Activity.request(attributes: RestActivityAttributes(planName: plan), content: content, pushType: nil)
        }
    }

    static func end() {
        for activity in Activity<RestActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
