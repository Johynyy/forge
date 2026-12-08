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
    /// Letzte 7 Tage (ohne heute): Datum, aktive und Grundumsatz-Kalorien.
    @Published var lastDays: [(date: Date, active: Double, resting: Double)] = []

    var totalToday: Double { activeToday + restingToday }

    func requestAccess() {
        guard available else { return }
        let read: Set<HKObjectType> = [
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.basalEnergyBurned),
            HKQuantityType(.heartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.restingHeartRate),
            HKCategoryType(.sleepAnalysis),
            HKObjectType.workoutType()
        ]
        // Schreiben: nur Trainings (damit sie in Health und der Fitness-App erscheinen).
        store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: read) { [weak self] _, _ in
            self?.refresh()
        }
    }

    /// Nur für Screenshots im Simulator.
    func useDemoValues() {
        activeToday = 412
        restingToday = 1684
        dailyAverage7 = 2650
        let cal = Calendar.current
        lastDays = (1...7).reversed().map { d in
            (cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: Date()))!, Double(300 + (d * 97) % 400), 1680)
        }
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
        var active: [Date: Double] = [:]
        var resting: [Date: Double] = [:]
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
                    lock.lock()
                    totals[stat.startDate, default: 0] += v
                    if id == .activeEnergyBurned { active[stat.startDate] = v } else { resting[stat.startDate] = v }
                    lock.unlock()
                }
                group.leave()
            }
            store.execute(q)
        }
        group.notify(queue: .main) { [weak self] in
            let days = totals.values.filter { $0 > 1200 }
            self?.dailyAverage7 = days.count >= 3 ? days.reduce(0, +) / Double(days.count) : nil
            self?.lastDays = totals.keys.sorted().map { ($0, active[$0] ?? 0, resting[$0] ?? 0) }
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

    // MARK: Schlaf, Erholung, Puls im Training

    /// Schlafdauer der letzten Nacht (18 Uhr gestern bis 14 Uhr heute). Überlappende Quellen werden zusammengeführt.
    func lastNightSleep(_ done: @escaping (TimeInterval?) -> Void) {
        guard available else { done(nil); return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .hour, value: -6, to: today)!
        let end = cal.date(byAdding: .hour, value: 14, to: today)!
        let pred = HKQuery.predicateForSamples(withStart: start, end: end)
        let q = HKSampleQuery(sampleType: HKCategoryType(.sleepAnalysis), predicate: pred, limit: HKObjectQueryNoLimit,
                              sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, samples, _ in
            let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
            let intervals = (samples as? [HKCategorySample] ?? [])
                .filter { asleep.contains($0.value) }
                .map { ($0.startDate, $0.endDate) }
                .sorted { $0.0 < $1.0 }
            var total: TimeInterval = 0
            var current: (Date, Date)?
            for iv in intervals {
                if let c = current, iv.0 <= c.1 { current = (c.0, max(c.1, iv.1)) }
                else { if let c = current { total += c.1.timeIntervalSince(c.0) }; current = iv }
            }
            if let c = current { total += c.1.timeIntervalSince(c.0) }
            DispatchQueue.main.async { done(total > 0 ? total : nil) }
        }
        store.execute(q)
    }

    /// Erholung aus HRV und Ruhepuls: letzter Wert vs. Durchschnitt der Woche davor.
    func recovery(_ done: @escaping (_ hrv: Double?, _ hrvAvg: Double?, _ rhr: Double?, _ rhrAvg: Double?) -> Void) {
        guard available else { done(nil, nil, nil, nil); return }
        let group = DispatchGroup()
        var hrv: (Double?, Double?) = (nil, nil)
        var rhr: (Double?, Double?) = (nil, nil)
        func latestAndAverage(_ id: HKQuantityTypeIdentifier, unit: HKUnit, _ set: @escaping (Double?, Double?) -> Void) {
            group.enter()
            let start = Date().addingTimeInterval(-8 * 86400)
            let q = HKSampleQuery(sampleType: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: start, end: Date()),
                                  limit: HKObjectQueryNoLimit,
                                  sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, _ in
                let values = (samples as? [HKQuantitySample] ?? []).map { $0.quantity.doubleValue(for: unit) }
                let latest = values.first
                let rest = values.dropFirst()
                set(latest, rest.isEmpty ? nil : rest.reduce(0, +) / Double(rest.count))
                group.leave()
            }
            store.execute(q)
        }
        latestAndAverage(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli)) { hrv = ($0, $1) }
        latestAndAverage(.restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute())) { rhr = ($0, $1) }
        group.notify(queue: .main) { done(hrv.0, hrv.1, rhr.0, rhr.1) }
    }

    /// Ø-Puls, Maximalpuls und aktive Kalorien in einem Zeitfenster (z. B. während des Trainings).
    func workoutStats(start: Date, end: Date, _ done: @escaping (_ avg: Double?, _ max: Double?, _ kcal: Double?) -> Void) {
        guard available else { done(nil, nil, nil); return }
        let pred = HKQuery.predicateForSamples(withStart: start, end: end)
        let group = DispatchGroup()
        var avg: Double?, mx: Double?, kcal: Double?
        group.enter()
        store.execute(HKStatisticsQuery(quantityType: HKQuantityType(.heartRate), quantitySamplePredicate: pred,
                                        options: [.discreteAverage, .discreteMax]) { _, stats, _ in
            let unit = HKUnit.count().unitDivided(by: .minute())
            avg = stats?.averageQuantity()?.doubleValue(for: unit)
            mx = stats?.maximumQuantity()?.doubleValue(for: unit)
            group.leave()
        })
        group.enter()
        store.execute(HKStatisticsQuery(quantityType: HKQuantityType(.activeEnergyBurned), quantitySamplePredicate: pred,
                                        options: .cumulativeSum) { _, stats, _ in
            kcal = stats?.sumQuantity()?.doubleValue(for: .kilocalorie())
            group.leave()
        })
        group.notify(queue: .main) { done(avg, mx, kcal) }
    }

    // MARK: Live-Puls während des Trainings

    /// Letzter Pulswert und wann er gemessen wurde.
    @Published var liveHeartRate: Double?
    @Published var liveHeartDate: Date?
    /// "Uhr-App" = live von FORGE auf der Uhr, "Apple Health" = von der Uhr über Health (kann verzögert sein).
    @Published var liveHeartSource: String?
    private var liveQuery: HKAnchoredObjectQuery?
    private var liveObserver: NSObjectProtocol?

    func startLiveHeart(since start: Date) {
        stopLiveHeart()
        if DemoData.isEnabled { liveHeartRate = 128; liveHeartDate = Date(); liveHeartSource = "Apple Health"; return }
        liveObserver = NotificationCenter.default.addObserver(forName: .forgeLiveHeartRate, object: nil, queue: .main) { [weak self] n in
            guard let hr = n.userInfo?["hr"] as? Double else { return }
            self?.liveHeartRate = hr
            self?.liveHeartDate = Date()
            self?.liveHeartSource = "Uhr-App"
        }
        guard available else { return }
        // Letzte 10 Minuten vor Start mitnehmen, damit sofort ein Wert da ist.
        let pred = HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-600), end: nil)
        let handler: (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = { [weak self] _, samples, _, _, _ in
            guard let latest = (samples as? [HKQuantitySample])?.max(by: { $0.endDate < $1.endDate }) else { return }
            let bpm = latest.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            DispatchQueue.main.async {
                guard let self else { return }
                // Werte von der FORGE-Uhr-App haben Vorrang, solange sie frisch sind.
                if self.liveHeartSource == "Uhr-App", let d = self.liveHeartDate, Date().timeIntervalSince(d) < 20 { return }
                if let d = self.liveHeartDate, latest.endDate < d { return }
                self.liveHeartRate = bpm
                self.liveHeartDate = latest.endDate
                self.liveHeartSource = "Apple Health"
            }
        }
        let q = HKAnchoredObjectQuery(type: HKQuantityType(.heartRate), predicate: pred, anchor: nil,
                                      limit: HKObjectQueryNoLimit, resultsHandler: handler)
        q.updateHandler = handler
        liveQuery = q
        store.execute(q)
    }

    func stopLiveHeart() {
        if let q = liveQuery { store.stop(q) }
        liveQuery = nil
        if let o = liveObserver { NotificationCenter.default.removeObserver(o) }
        liveObserver = nil
        liveHeartRate = nil
        liveHeartDate = nil
        liveHeartSource = nil
    }

    // MARK: Training in Apple Health speichern

    /// Speichert ein Handy-Training als „Traditionelles Krafttraining“.
    /// Kalorien werden nicht dazu geschrieben, damit sie nicht doppelt gezählt werden (die Uhr misst sie schon).
    func saveWorkout(start: Date, end: Date, planName: String, sets: Int, volume: Double) {
        guard available, !DemoData.isEnabled,
              store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        builder.beginCollection(withStart: start) { ok, _ in
            guard ok else { return }
            builder.addMetadata([HKMetadataKeyWorkoutBrandName: "FORGE · \(planName)",
                                 "FORGESets": sets, "FORGEVolumeKg": Int(volume)]) { _, _ in
                builder.endCollection(withEnd: end) { ok, _ in
                    guard ok else { return }
                    builder.finishWorkout { _, _ in }
                }
            }
        }
    }
}

extension Notification.Name {
    static let forgeLiveHeartRate = Notification.Name("forgeLiveHeartRate")
}
