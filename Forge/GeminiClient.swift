import Foundation
import Security
import UIKit

// MARK: - Schlüsselbund (sicherer Speicher für den API-Schlüssel)

enum Keychain {
    private static let service = "ch.forgefit.app"

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecAttrAccount as String: key,
                                    kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var out: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ value: String?, for key: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service,
                                   kSecAttrAccount as String: key]
        SecItemDelete(base as CFDictionary)
        guard let value, !value.isEmpty, let data = value.data(using: .utf8) else { return }
        var add = base
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}

// MARK: - Antwort der KI

struct FoodAnalysis: Codable {
    struct Item: Codable {
        var name: String
        var grams: Double?
        var kcal: Double
        var protein: Double
        var carbs: Double
        var fat: Double

        private enum CodingKeys: String, CodingKey { case name, grams, kcal, protein, carbs, fat }

        /// Tolerant: akzeptiert Zahlen auch als Text ("120", "120 g", "12,5").
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func num(_ k: CodingKeys) -> Double? {
                if let d = try? c.decode(Double.self, forKey: k) { return d }
                if let s = try? c.decode(String.self, forKey: k) {
                    let cleaned = s.replacingOccurrences(of: ",", with: ".")
                        .filter { $0.isNumber || $0 == "." }
                    return Double(cleaned)
                }
                return nil
            }
            name = (try? c.decode(String.self, forKey: .name)) ?? "Lebensmittel"
            grams = num(.grams)
            kcal = num(.kcal) ?? 0
            protein = num(.protein) ?? 0
            carbs = num(.carbs) ?? 0
            fat = num(.fat) ?? 0
        }
    }
    var title: String
    var items: [Item]
    var confidence: String?
    var note: String?
}

enum GeminiError: LocalizedError {
    case noKey, invalidKey, quota, noModel, badResponse(String), network(String)

    var errorDescription: String? {
        switch self {
        case .noKey: return "Noch kein Gemini-Schlüssel eingetragen."
        case .invalidKey: return "Der Gemini-Schlüssel ist ungültig. Bitte im Profil prüfen."
        case .quota: return "Das Gratis-Tageslimit von Gemini ist erreicht. Morgen geht es wieder, oder trag es heute manuell ein."
        case .noModel: return "Kein passendes Gratis-Modell gefunden."
        case .badResponse(let s): return "Die KI-Antwort war unvollständig. \(s)"
        case .network(let s): return "Keine Verbindung zu Gemini. \(s)"
        }
    }
}

// MARK: - Client

/// Spricht direkt mit der Gemini-API von Google (Gratis-Kontingent).
/// Wählt selbst ein verfügbares „Flash“-Modell und weicht bei Limit/Fehler auf das nächste aus.
final class GeminiClient {
    static let shared = GeminiClient()
    private let base = "https://generativelanguage.googleapis.com/v1beta"
    private let keyName = "gemini-api-key"
    private let modelCacheKey = "gemini-models"

    var apiKey: String? {
        get { Keychain.get(keyName) }
        set {
            Keychain.set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: keyName)
            UserDefaults.standard.removeObject(forKey: modelCacheKey)
        }
    }

    var hasKey: Bool { !(apiKey ?? "").isEmpty }

    private func request(_ path: String, body: [String: Any]? = nil) async throws -> (Data, Int) {
        guard let key = apiKey, !key.isEmpty else { throw GeminiError.noKey }
        guard let url = URL(string: base + path) else { throw GeminiError.noModel }
        var req = URLRequest(url: url)
        req.timeoutInterval = 60
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            return (data, (resp as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw GeminiError.network(error.localizedDescription)
        }
    }

    /// Verfügbare Flash-Modelle, beste zuerst (stabil vor Vorschau, neuere Version zuerst).
    func availableModels(refresh: Bool = false) async throws -> [String] {
        if !refresh, let cached = UserDefaults.standard.stringArray(forKey: modelCacheKey), !cached.isEmpty { return cached }
        let (data, status) = try await request("/models?pageSize=200")
        if status == 400 || status == 401 || status == 403 { throw GeminiError.invalidKey }
        guard status == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = json["models"] as? [[String: Any]] else { throw GeminiError.noModel }
        let excluded = ["image", "tts", "audio", "live", "embedding", "vision-only", "robotics", "computer-use", "native"]
        let names: [String] = models.compactMap { m in
            guard let name = m["name"] as? String,
                  let methods = m["supportedGenerationMethods"] as? [String], methods.contains("generateContent") else { return nil }
            let lower = name.lowercased()
            guard lower.contains("flash"), !excluded.contains(where: { lower.contains($0) }) else { return nil }
            return name.replacingOccurrences(of: "models/", with: "")
        }
        func version(_ n: String) -> Double {
            let parts = n.split(separator: "-")
            for p in parts { if let v = Double(p) { return v } }
            return 0
        }
        func score(_ n: String) -> Double {
            var s = version(n) * 10
            if n.contains("preview") || n.contains("exp") { s -= 5 }
            if n.contains("lite") { s -= 2 }
            if n.hasSuffix("latest") { s += 1 }
            return s
        }
        let sorted = Array(Set(names)).sorted { score($0) > score($1) }
        guard !sorted.isEmpty else { throw GeminiError.noModel }
        UserDefaults.standard.set(sorted, forKey: modelCacheKey)
        return sorted
    }

    /// Prüft den Schlüssel und gibt das gewählte Modell zurück.
    func test() async throws -> String {
        let models = try await availableModels(refresh: true)
        return models[0]
    }

    func analyzeFood(image: UIImage?, text: String, meal: MealType) async throws -> FoodAnalysis {
        var parts: [[String: Any]] = [["text": Self.prompt(text: text, meal: meal, hasImage: image != nil)]]
        if let image, let jpeg = image.resized(maxSide: 1024).jpegData(compressionQuality: 0.7) {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": jpeg.base64EncodedString()]])
        }
        let body: [String: Any] = [
            "contents": [["role": "user", "parts": parts]],
            "generationConfig": ["responseMimeType": "application/json", "temperature": 0.2]
        ]
        let models = try await availableModels()
        var lastError: Error = GeminiError.noModel
        for model in models.prefix(4) {
            do {
                let (data, status) = try await request("/models/\(model):generateContent", body: body)
                switch status {
                case 200: return try Self.parse(data)
                case 400, 401, 403:
                    if let s = String(data: data, encoding: .utf8), s.contains("API_KEY") || s.contains("API key") { throw GeminiError.invalidKey }
                    lastError = GeminiError.badResponse("Code \(status)")
                case 429: lastError = GeminiError.quota
                default: lastError = GeminiError.badResponse("Code \(status)")
                }
            } catch GeminiError.invalidKey {
                throw GeminiError.invalidKey
            } catch {
                lastError = error
            }
        }
        // Modellliste könnte veraltet sein: beim nächsten Mal neu laden.
        UserDefaults.standard.removeObject(forKey: modelCacheKey)
        throw lastError
    }

    static func prompt(text: String, meal: MealType, hasImage: Bool) -> String {
        """
        Du bist ein erfahrener Ernährungsberater. Schätze die Nährwerte einer Mahlzeit (\(meal.name)).
        \(hasImage ? "Analysiere das Foto. Schätze Portionsgrössen realistisch anhand von Teller, Besteck und Verpackungen." : "Es gibt kein Foto, nur die Beschreibung.")
        \(text.isEmpty ? "" : "Beschreibung der Person (hat Vorrang vor dem Foto, besonders bei Mengen): \(text)")

        Regeln:
        - Zerlege die Mahlzeit in einzelne Lebensmittel.
        - Namen auf Deutsch (Schweizer Schreibweise, kein ß), kurz.
        - grams = geschätzte Menge in Gramm (oder Milliliter bei Getränken).
        - kcal, protein, carbs, fat = Werte für genau diese Menge, als Zahlen ohne Einheit.
        - Versteckte Kalorien mitzählen (Öl, Butter, Saucen, Dressing), wenn sie wahrscheinlich sind.
        - Wenn etwas unklar ist, nimm die wahrscheinlichste übliche Portion.
        - confidence: "hoch", "mittel" oder "tief".
        - note: ein kurzer Satz auf Deutsch (z. B. was unsicher war).

        Antworte NUR mit JSON genau in diesem Format:
        {"title": "kurzer Name der Mahlzeit", "items": [{"name": "…", "grams": 0, "kcal": 0, "protein": 0, "carbs": 0, "fat": 0}], "confidence": "mittel", "note": "…"}
        """
    }

    static func parse(_ data: Data) throws -> FoodAnalysis {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { throw GeminiError.badResponse("Keine Antwort.") }
        var text = parts.compactMap { $0["text"] as? String }.joined()
        text = text.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") {
            text = String(text[start...end])
        }
        guard let jsonData = text.data(using: .utf8),
              let result = try? JSONDecoder().decode(FoodAnalysis.self, from: jsonData), !result.items.isEmpty else {
            throw GeminiError.badResponse("Bitte nochmals versuchen.")
        }
        return result
    }
}
