import Foundation
import WatchConnectivity

/// Daten auf der Uhr. Funktioniert komplett ohne Handy in der Nähe:
/// Pläne werden lokal gespeichert, fertige Trainings warten in der Warteschlange,
/// bis das Handy wieder erreichbar ist.
final class WatchStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published var plans: [WorkoutPlan] = []
    @Published var customExercises: [Exercise] = []
    @Published var lastSets: [String: [LoggedSet]] = [:]
    @Published var lastSync: Date?
    /// Auf der Uhr gemachte Trainings, die das Handy evtl. noch nicht kennt.
    private var pending: [String: [LoggedSet]] = [:]
    private var pendingDate: Date?

    private let url: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("watch-context.json")
    }()

    override init() {
        super.init()
        if let data = try? Data(contentsOf: url), let ctx = try? JSONDecoder.watch.decode(WatchContext.self, from: data) {
            apply(ctx)
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    private func apply(_ ctx: WatchContext) {
        plans = ctx.plans
        customExercises = ctx.customExercises
        lastSets = ctx.lastSets
        lastSync = ctx.sentAt
    }

    private func save() {
        let ctx = WatchContext(plans: plans, customExercises: customExercises, lastSets: lastSets, sentAt: lastSync ?? Date())
        if let data = try? JSONEncoder.watch.encode(ctx) { try? data.write(to: url, options: .atomic) }
    }

    /// Fertiges Training speichern und ans Handy schicken (kommt an, sobald das Handy erreichbar ist).
    func finish(_ log: WorkoutLog) {
        for ex in log.exercises where !ex.workSets.isEmpty {
            lastSets[ex.exerciseId] = ex.sets
            pending[ex.exerciseId] = ex.sets
        }
        pendingDate = log.end
        save()
        if let data = try? JSONEncoder.watch.encode(log) {
            WCSession.default.transferUserInfo(["log": data])
        }
    }

    func requestUpdate() {
        guard WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["request": "context"], replyHandler: nil, errorHandler: nil)
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let ctx = session.receivedApplicationContext
        if !ctx.isEmpty { handle(ctx) }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    private func handle(_ dict: [String: Any]) {
        guard let data = dict["context"] as? Data,
              let ctx = try? JSONDecoder.watch.decode(WatchContext.self, from: data) else { return }
        DispatchQueue.main.async {
            self.apply(ctx)
            if let pd = self.pendingDate, ctx.sentAt < pd {
                // Handy-Daten sind älter als das letzte Uhr-Training: lokale Werte behalten.
                for (id, sets) in self.pending { self.lastSets[id] = sets }
            } else {
                self.pending = [:]
                self.pendingDate = nil
            }
            self.save()
        }
    }
}

extension JSONEncoder {
    static var watch: JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }
}

extension JSONDecoder {
    static var watch: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }
}
