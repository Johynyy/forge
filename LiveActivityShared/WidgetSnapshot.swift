import Foundation
import Security

/// Daten fürs Homescreen-Widget. Die App schreibt sie, das Widget liest sie.
/// Geteilt über einen gemeinsamen Schlüsselbund-Eintrag (funktioniert auch mit gratis Apple-ID,
/// anders als „App Groups“, deren Unterstützung bei gratis Teams unklar ist).
struct WidgetSnapshot: Codable {
    var nextPlan: String
    var planIndex: Int
    var exercises: Int
    var sets: Int
    /// Trainingstage der letzten 3 Wochen.
    var trainingDates: [Date]
    /// Geplante Wochentage (1 = So … 7 = Sa).
    var plannedWeekdays: [Int]
    var streakWeeks: Int
    var deload: Bool
    var updated: Date

    /// „B“ aus „Tag B“, sonst der erste Buchstabe.
    var letter: String {
        let last = nextPlan.split(separator: " ").last.map(String.init) ?? nextPlan
        return String((last.count == 1 ? last : nextPlan).prefix(1)).uppercased()
    }

    static let example = WidgetSnapshot(nextPlan: "Tag B", planIndex: 1, exercises: 7, sets: 20,
                                        trainingDates: [Date().addingTimeInterval(-86400 * 2)],
                                        plannedWeekdays: [2, 4, 6], streakWeeks: 8, deload: false, updated: Date())
}

enum SharedSnapshotStore {
    private static let service = "forge.widget"
    private static let account = "snapshot"

    /// z. B. „WAUS673ALB.ch.forgefit.app.k7q3.shared“ (aus der Info.plist).
    private static var group: String? {
        guard let g = Bundle.main.object(forInfoDictionaryKey: "ForgeSharedKeychainGroup") as? String,
              !g.isEmpty, !g.contains("$") else { return nil }
        return g
    }

    private static func baseQuery() -> [String: Any]? {
        guard let group else { return nil }
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
                kSecAttrAccessGroup as String: group]
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard var q = baseQuery(), let data = try? JSONEncoder().encode(snapshot) else { return }
        let attrs: [String: Any] = [kSecValueData as String: data,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        let status = SecItemUpdate(q as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            q.merge(attrs) { $1 }
            SecItemAdd(q as CFDictionary, nil)
        }
    }

    static func load() -> WidgetSnapshot? {
        guard var q = baseQuery() else { return nil }
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
