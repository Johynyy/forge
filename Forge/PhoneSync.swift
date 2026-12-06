import Foundation
import WatchConnectivity

/// Verbindung zur Apple Watch:
/// - Handy → Uhr: Pläne + letzte Gewichte (applicationContext, kommt an sobald die Uhr erreichbar ist)
/// - Uhr → Handy: fertige Trainings (transferUserInfo, wird zwischengespeichert, wenn das Handy in der Garderobe ist)
final class PhoneSync: NSObject, WCSessionDelegate {
    private weak var store: AppStore?

    init(store: AppStore) {
        self.store = store
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func push() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              let store, let data = try? JSONEncoder.forge.encode(store.watchContext()) else { return }
        try? WCSession.default.updateApplicationContext(["context": data])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.push() }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["log"] as? Data,
              let log = try? JSONDecoder.forge.decode(WorkoutLog.self, from: data) else { return }
        DispatchQueue.main.async {
            self.store?.addLog(log)
            self.push()
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if message["request"] as? String == "context" {
            DispatchQueue.main.async { self.push() }
        }
        if let hr = message["hr"] as? Double {
            NotificationCenter.default.post(name: .forgeLiveHeartRate, object: nil, userInfo: ["hr": hr])
        }
    }
}
