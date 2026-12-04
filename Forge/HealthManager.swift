import Foundation
import HealthKit

/// Liest den Tagesverbrauch aus Apple Health (die Uhr misst ihn den ganzen Tag).
final class HealthManager: ObservableObject {
    private let store = HKHealthStore()
    @Published var activeToday: Double = 0
    @Published var restingToday: Double = 0
    @Published var available = HKHealthStore.isHealthDataAvailable()
    /// Ø Gesamtverbrauch pro Tag (aktiv + Grundumsatz) der letzten 7 vollen Tage.
    @Published var dailyAverage7: Double?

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
        dailyAverage7 = 2650
        available = true
    }

    func refresh() {
        guard available, !DemoData.isEnabled else { return }
        sumToday(.activeEnergyBurned) { [weak self] v in self?.activeToday = v }
        sumToday(.basalEnergyBurned) { [weak self] v in self?.restingToday = v }
        refreshAverage()
    }

    /// Nur Tage mit genug Daten zählen (Uhr getragen), sonst wäre der Schnitt zu tief.
    private func refreshAverage() {
        let cal = Calendar.current
        let end = cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .day, value: -7, to: end) else { return }
        var totals: [Date: Double] = [:]
        let group = DispatchGroup()
        let lock = NSLock()
        for id in [HKQuantityTypeIdentifier.activeEnergyBurned, .basalEnergyBurned] {
            group.enter()
            let q = HKStatisticsCollectionQuery(quantityType: HKQuantityType(id),
                                                quantitySamplePredicate: HKQuery.predicateForSamples(withStart: start, end: end),
                                                options: .cumulativeSum, anchorDate: start,
                                                intervalComponents: DateComponents(day: 1))
            q.initialResultsHandler = { _, results, _ in
                results?.enumerateStatistics(from: start, to: end) { stat, _ in
                    let v = stat.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                    lock.lock(); totals[stat.startDate, default: 0] += v; lock.unlock()
                }
                group.leave()
            }
            store.execute(q)
        }
        group.notify(queue: .main) { [weak self] in
            let days = totals.values.filter { $0 > 1200 }
            self?.dailyAverage7 = days.count >= 3 ? days.reduce(0, +) / Double(days.count) : nil
        }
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
