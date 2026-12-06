import Foundation
import HealthKit
import WatchKit
import WatchConnectivity

/// Startet ein echtes Apple-Workout (Krafttraining): Puls und Kalorien live,
/// Speicherung in Apple Health und in den Fitness-Ringen.
final class WorkoutManager: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    @Published var heartRate: Double = 0
    @Published var averageHeartRate: Double = 0
    @Published var maxHeartRate: Double = 0
    @Published var activeEnergy: Double = 0
    @Published var running = false
    @Published var paused = false
    @Published var errorText: String?

    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned),
                                       HKQuantityType(.basalEnergyBurned), HKObjectType.activitySummaryType()]
        healthStore.requestAuthorization(toShare: share, read: read) { _, _ in }
    }

    func start() {
        heartRate = 0; averageHeartRate = 0; maxHeartRate = 0; activeEnergy = 0; errorText = nil
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        do {
            let s = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            let b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)
            s.delegate = self
            b.delegate = self
            session = s
            builder = b
            let start = Date()
            s.startActivity(with: start)
            b.beginCollection(withStart: start) { _, _ in }
            running = true
            paused = false
        } catch {
            errorText = "Puls-Messung konnte nicht starten. Training läuft trotzdem."
        }
    }

    func togglePause() {
        guard let session else { return }
        if paused { session.resume() } else { session.pause() }
    }

    /// Beendet das Workout und speichert es in Apple Health.
    func end(completion: @escaping () -> Void) {
        guard let session, let builder else { completion(); return }
        session.end()
        builder.endCollection(withEnd: Date()) { _, _ in
            builder.finishWorkout { _, _ in
                DispatchQueue.main.async {
                    self.running = false
                    completion()
                }
            }
        }
    }

    /// Verwirft das Workout, ohne zu speichern.
    func discard() {
        session?.end()
        builder?.discardWorkout()
        running = false
    }

    // MARK: Delegates

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            self.paused = toState == .paused
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async { self.errorText = error.localizedDescription }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            guard let qt = type as? HKQuantityType, let stats = workoutBuilder.statistics(for: qt) else { continue }
            if qt == HKQuantityType(.heartRate) {
                let unit = HKUnit.count().unitDivided(by: .minute())
                let now = stats.mostRecentQuantity()?.doubleValue(for: unit) ?? 0
                let avg = stats.averageQuantity()?.doubleValue(for: unit) ?? 0
                let mx = stats.maximumQuantity()?.doubleValue(for: unit) ?? 0
                DispatchQueue.main.async {
                    self.heartRate = now
                    self.averageHeartRate = avg
                    self.maxHeartRate = mx
                    self.sendLiveHeartRate(now)
                }
            } else if qt == HKQuantityType(.activeEnergyBurned) {
                let kcal = stats.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                DispatchQueue.main.async { self.activeEnergy = kcal }
            }
        }
    }

    /// Puls live ans Handy schicken, wenn es erreichbar ist (höchstens alle 3 Sekunden).
    private var lastHeartSend = Date.distantPast
    private func sendLiveHeartRate(_ bpm: Double) {
        guard bpm > 0, Date().timeIntervalSince(lastHeartSend) > 3,
              WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isReachable else { return }
        lastHeartSend = Date()
        WCSession.default.sendMessage(["hr": bpm], replyHandler: nil, errorHandler: nil)
    }
}
