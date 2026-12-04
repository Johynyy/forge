import Foundation
import HealthKit

/// Liest den Tagesverbrauch aus Apple Health (die Uhr misst ihn den ganzen Tag).
final class HealthManager: ObservableObject {
    private let store = HKHealthStore()
    @Published var activeToday: Double = 0
    @Published var restingToday: Double = 0
    @Published var available = HKHealthStore.isHealthDataAvailable()

    var totalToday: Double { activeToday + restingToday }

    func requestAccess() {
        guard available else { return }
        let read: Set<HKObjectType> = [
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.basalEnergyBurned),
            HKQuantityType(.heartRate),
            HKObjectType.workoutType()
        ]
        store.requestAuthorization(toShare: [], read: read) { [weak self] _, _ in
            self?.refresh()
        }
    }

    /// Nur für Screenshots im Simulator.
    func useDemoValues() {
        activeToday = 412
        restingToday = 1684
        available = true
    }

    func refresh() {
        guard available, !DemoData.isEnabled else { return }
        sumToday(.activeEnergyBurned) { [weak self] v in self?.activeToday = v }
        sumToday(.basalEnergyBurned) { [weak self] v in self?.restingToday = v }
    }

    private func sumToday(_ id: HKQuantityTypeIdentifier, _ done: @escaping (Double) -> Void) {
        let type = HKQuantityType(id)
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
            let v = stats?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
            DispatchQueue.main.async { done(v) }
        }
        store.execute(q)
    }
}
