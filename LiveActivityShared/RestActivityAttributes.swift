import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Daten für die Pause auf dem Sperrbildschirm (Live-Aktivität).
/// Diese Datei gehört zur App und zur Widget-Erweiterung.
struct RestActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var endDate: Date
        var startDate: Date
        var nextExercise: String
        var nextSet: String
    }
    var planName: String
}
#endif
