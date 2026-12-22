import Foundation

struct AppSettings: Codable, Hashable {
    var defaultRest: Int = 120
    var heightCm: Double? = nil
    var birthYear: Int? = nil
    var trainingReminder = false
    /// "m" oder "w" (nur für die Formel, falls Apple Health keine Werte liefert).
    var sex: String = "m"
    /// Kalorienüberschuss für den Muskelaufbau.
    var surplus: Int = 400
    var mealReminder = false
    /// Wochentage fürs Training (1 = Sonntag, 2 = Montag … 7 = Samstag).
    var trainingDays: [Int] = SamplePlans.trainingDays
    var trainingHour: Int = 17
    var waterGoal: Int = 2500
    var weeklyReport = true
    /// Lockere Woche aktiv bis …
    var deloadUntil: Date? = nil
    /// Vorschlag „lockere Woche“ erst wieder ab …
    var deloadSnoozeUntil: Date? = nil
    /// Ende der letzten lockeren Woche.
    var lastDeloadEnd: Date? = nil
    /// Trainings vom Handy in Apple Health speichern.
    var saveToHealth = true

    init() {}

    // Fehlende Felder (ältere Datei) bekommen den Standardwert, statt das Laden scheitern zu lassen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        defaultRest = try c.decodeIfPresent(Int.self, forKey: .defaultRest) ?? d.defaultRest
        heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm)
        birthYear = try c.decodeIfPresent(Int.self, forKey: .birthYear)
        trainingReminder = try c.decodeIfPresent(Bool.self, forKey: .trainingReminder) ?? d.trainingReminder
        sex = try c.decodeIfPresent(String.self, forKey: .sex) ?? d.sex
        surplus = try c.decodeIfPresent(Int.self, forKey: .surplus) ?? d.surplus
        mealReminder = try c.decodeIfPresent(Bool.self, forKey: .mealReminder) ?? d.mealReminder
        trainingDays = try c.decodeIfPresent([Int].self, forKey: .trainingDays) ?? d.trainingDays
        trainingHour = try c.decodeIfPresent(Int.self, forKey: .trainingHour) ?? d.trainingHour
        waterGoal = try c.decodeIfPresent(Int.self, forKey: .waterGoal) ?? d.waterGoal
        weeklyReport = try c.decodeIfPresent(Bool.self, forKey: .weeklyReport) ?? d.weeklyReport
        deloadUntil = try c.decodeIfPresent(Date.self, forKey: .deloadUntil)
        deloadSnoozeUntil = try c.decodeIfPresent(Date.self, forKey: .deloadSnoozeUntil)
        lastDeloadEnd = try c.decodeIfPresent(Date.self, forKey: .lastDeloadEnd)
        saveToHealth = try c.decodeIfPresent(Bool.self, forKey: .saveToHealth) ?? d.saveToHealth
    }
}
