import Foundation
import UserNotifications

/// Mit einer gratis Apple-ID läuft die App 7 Tage. Hier wird das Ablaufdatum
/// aus der eingebetteten Signatur gelesen, damit die App rechtzeitig erinnert.
enum AppExpiry {
    static var expirationDate: Date? { profile?["ExpirationDate"] as? Date }

    /// Team-ID aus der Signatur (z. B. „AB12CD34EF“).
    static var teamID: String? { (profile?["TeamIdentifier"] as? [String])?.first }

    private static var profile: [String: Any]? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .isoLatin1),
              let start = text.range(of: "<?xml"),
              let end = text.range(of: "</plist>") else { return nil }
        let xml = String(text[start.lowerBound..<end.upperBound])
        guard let plistData = xml.data(using: .isoLatin1),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else { return nil }
        return plist
    }

    static var daysLeft: Int? {
        guard let date = expirationDate else { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: date).day
    }

    /// Erinnerung 2 Tage und 1 Tag vor Ablauf und 6 Stunden vorher.
    static func scheduleReminder() {
        guard let exp = expirationDate else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            center.removePendingNotificationRequests(withIdentifiers: ["expiry-2", "expiry-1", "expiry-0"])
            for (id, offset) in [("expiry-2", -50.0 * 3600), ("expiry-1", -26.0 * 3600), ("expiry-0", -6.0 * 3600)] {
                let fire = exp.addingTimeInterval(offset)
                guard fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = "FORGE kurz erneuern"
                content.body = "Mac öffnen, iPhone verbinden und in Xcode ▶︎ drücken. Deine Daten bleiben erhalten."
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }
}
