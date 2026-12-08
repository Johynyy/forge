import Foundation
import UserNotifications

/// Lokale Erinnerungen (laufen ohne Internet und ohne Server).
enum Reminders {
    private static let ids = ["meal-evening", "weekly-report", "train-1", "train-2", "train-3", "train-4", "train-5", "train-6", "train-7"]

    /// IDs der einzelnen Trainingstag-Erinnerungen der nächsten 4 Wochen.
    private static func dayIds() -> [(id: String, date: Date)] {
        let cal = Calendar.current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let today = cal.startOfDay(for: Date())
        return (0..<28).compactMap { o in
            guard let d = cal.date(byAdding: .day, value: o, to: today) else { return nil }
            return ("train-\(f.string(from: d))", d)
        }
    }

    /// `trainedToday`: Schon trainiert → heute keine Erinnerung mehr.
    static func apply(_ s: AppSettings, trainedToday: Bool = false) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids + dayIds().map(\.id))
        guard s.mealReminder || s.trainingReminder || s.weeklyReport, !DemoData.isEnabled else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            if s.mealReminder {
                let c = UNMutableNotificationContent()
                c.title = "Schon alles eingetragen?"
                c.body = "Kurz das Essen von heute eintragen. Als Hardgainer zählt jede Mahlzeit."
                var dc = DateComponents(); dc.hour = 20; dc.minute = 0
                center.add(UNNotificationRequest(identifier: "meal-evening", content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
            }
            if s.weeklyReport {
                let c = UNMutableNotificationContent()
                c.title = "Dein Wochenbericht ist da 📊"
                c.body = "Schau, wo du diese Woche stärker geworden bist."
                var dc = DateComponents(); dc.weekday = 1; dc.hour = 18; dc.minute = 0
                center.add(UNNotificationRequest(identifier: "weekly-report", content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
            }
            if s.trainingReminder {
                // Einzelne Termine statt Wiederholung: so fällt die Erinnerung weg, wenn du heute schon trainiert hast.
                let cal = Calendar.current
                for (i, item) in dayIds().enumerated() {
                    let weekday = cal.component(.weekday, from: item.date)
                    guard s.trainingDays.contains(weekday),
                          let fire = cal.date(bySettingHour: s.trainingHour, minute: 0, second: 0, of: item.date),
                          fire > Date(), !(i == 0 && trainedToday) else { continue }
                    let c = UNMutableNotificationContent()
                    c.title = "Heute ist Trainingstag 💪"
                    c.body = "Öffne FORGE, dein nächstes Training wartet."
                    c.sound = .default
                    let dc = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                    center.add(UNNotificationRequest(identifier: item.id, content: c,
                                                     trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)))
                }
            }
        }
    }
}
