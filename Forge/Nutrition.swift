import Foundation
import SwiftUI

// MARK: - Modelle

enum MealType: String, Codable, CaseIterable, Identifiable {
    case fruehstueck, mittag, abend, snack
    var id: String { rawValue }

    var name: String {
        switch self {
        case .fruehstueck: return "Frühstück"
        case .mittag: return "Mittagessen"
        case .abend: return "Abendessen"
        case .snack: return "Snacks"
        }
    }

    var icon: String {
        switch self {
        case .fruehstueck: return "sunrise.fill"
        case .mittag: return "sun.max.fill"
        case .abend: return "moon.stars.fill"
        case .snack: return "takeoutbag.and.cup.and.straw.fill"
        }
    }

    /// Passende Mahlzeit zur aktuellen Uhrzeit.
    static var forNow: MealType {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 4..<11: return .fruehstueck
        case 11..<15: return .mittag
        case 17..<22: return .abend
        default: return .snack
        }
    }
}

struct Macros: Codable, Hashable {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0

    static let zero = Macros()
    static func + (a: Macros, b: Macros) -> Macros {
        Macros(kcal: a.kcal + b.kcal, protein: a.protein + b.protein, carbs: a.carbs + b.carbs, fat: a.fat + b.fat)
    }
}

struct FoodItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var grams: Double?
    var macros: Macros
}

struct FoodEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var meal: MealType
    var title: String
    var items: [FoodItem]
    /// Dateiname des Fotos im Dokumente-Ordner (optional).
    var photo: String? = nil
    var note: String? = nil
    var confidence: String? = nil

    var macros: Macros { items.reduce(.zero) { $0 + $1.macros } }
}

struct NutritionGoals {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var maintenance: Double
    var surplus: Double
    var source: String
}

// MARK: - Fotos

enum FoodPhotos {
    static var folder: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("food", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func save(_ image: UIImage) -> String? {
        guard let data = image.resized(maxSide: 1024).jpegData(compressionQuality: 0.7) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do { try data.write(to: folder.appendingPathComponent(name)); return name } catch { return nil }
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(name).path)
    }

    static func delete(_ name: String?) {
        guard let name else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
    }
}

extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - Store-Erweiterung

extension AppStore {
    static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    func dayKey(_ date: Date) -> String { AppStore.dayKeyFormatter.string(from: date) }

    func foods(on day: Date) -> [FoodEntry] {
        foods.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }

    func eaten(on day: Date) -> Macros { foods(on: day).reduce(.zero) { $0 + $1.macros } }

    func waterMl(on day: Date) -> Int { water[dayKey(day)] ?? 0 }

    func addWater(_ ml: Int, on day: Date) {
        let key = dayKey(day)
        water[key] = max(0, (water[key] ?? 0) + ml)
    }

    func deleteFood(_ entry: FoodEntry) {
        FoodPhotos.delete(entry.photo)
        foods.removeAll { $0.id == entry.id }
    }

    func saveFood(_ entry: FoodEntry) {
        if let i = foods.firstIndex(where: { $0.id == entry.id }) { foods[i] = entry } else { foods.append(entry) }
    }

    var age: Int? {
        guard let y = settings.birthYear, y > 1900 else { return nil }
        return Calendar.current.component(.year, from: Date()) - y
    }

    /// Ziele für einen Hardgainer:
    /// Erhaltungsbedarf = echter Durchschnittsverbrauch der letzten 7 Tage aus Apple Health
    /// (falls nicht verfügbar: Mifflin-St-Jeor-Formel × 1.55), plus Überschuss.
    /// Eiweiss 2 g/kg, Fett 25 % der Kalorien, Rest Kohlenhydrate.
    func nutritionGoals(healthAverage: Double?) -> NutritionGoals {
        let weight = latestWeight ?? 70
        var maintenance: Double
        var source: String
        if let avg = healthAverage, avg > 1200 {
            maintenance = avg
            source = "Ø Verbrauch der letzten 7 Tage (Apple Health)"
        } else {
            let height = settings.heightCm ?? 178
            let age = Double(self.age ?? 22)
            let bmr = 10 * weight + 6.25 * height - 5 * age + (settings.sex == "w" ? -161 : 5)
            maintenance = bmr * 1.55
            source = "Formel aus Gewicht, Grösse und Alter"
        }
        let surplus = Double(settings.surplus)
        let kcal = ((maintenance + surplus) / 10).rounded() * 10
        let protein = (weight * 2.0).rounded()
        let fat = (kcal * 0.25 / 9).rounded()
        let carbs = max(0, ((kcal - protein * 4 - fat * 9) / 4).rounded())
        return NutritionGoals(kcal: kcal, protein: protein, carbs: carbs, fat: fat,
                              maintenance: maintenance, surplus: surplus, source: source)
    }

    /// Gewichtsveränderung pro Woche über die letzten ~3 Wochen (nil, wenn zu wenig Daten).
    var weeklyWeightChange: Double? {
        let since = Date().addingTimeInterval(-24 * 86400)
        let pts = body.filter { $0.weight != nil && $0.date >= since }.sorted { $0.date < $1.date }
        guard let first = pts.first, let last = pts.last, let w0 = first.weight, let w1 = last.weight else { return nil }
        let days = last.date.timeIntervalSince(first.date) / 86400
        guard days >= 12 else { return nil }
        return (w1 - w0) / days * 7
    }
}
