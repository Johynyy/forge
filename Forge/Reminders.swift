import Foundation
import UserNotifications

/// Lokale Erinnerungen (laufen ohne Internet und ohne Server).
enum Reminders {
    private static let ids = ["meal-evening", "weekly-report", "train-1", "train-2", "train-3", "train-4", "train-5", "train-6", "train-7"]

    static func apply(_ s: AppSettings) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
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
                for day in s.trainingDays where (1...7).contains(day) {
                    let c = UNMutableNotificationContent()
                    c.title = "Heute ist Trainingstag 💪"
                    c.body = "Uhr an, Handy in die Garderobe. FORGE zeigt dir dein nächstes Training."
                    var dc = DateComponents(); dc.weekday = day; dc.hour = s.trainingHour; dc.minute = 0
                    center.add(UNNotificationRequest(identifier: "train-\(day)", content: c,
                                                     trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
                }
            }
        }
    }
}
