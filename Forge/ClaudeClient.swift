import Foundation
import UIKit

/// Claude über die offizielle Messages-API (für Swift gibt es kein offizielles SDK → direkter HTTP-Aufruf).
/// Braucht einen eigenen API-Schlüssel von console.anthropic.com. Kosten pro Nutzung (nicht im Claude-Abo enthalten).
final class ClaudeClient {
    static let shared = ClaudeClient()
    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private let keyName = "claude-api-key"

    static let models: [(id: String, name: String)] = [
        ("claude-opus-5-5", "Claude Opus 5.5 (genauer, ca. 1–2 Rp. pro Foto)"),
        ("claude-haiku-5-5", "Claude Haiku 5.5 (günstiger, unter 0.1 Rp. pro Foto)")
    ]

    var apiKey: String? {
        get { Keychain.get(keyName) }
        set { Keychain.set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: keyName) }
    }
    var hasKey: Bool { !(apiKey ?? "").isEmpty }

    private func headers(_ req: inout URLRequest, model: String) throws {
        guard let key = apiKey, !key.isEmpty else { throw GeminiError.noKey }
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if model.hasPrefix("claude-opus") {
            // Bei einer Ablehnung durch Sicherheitsfilter automatisch auf ein anderes Modell ausweichen.
            req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
    }

    /// Prüft den Schlüssel mit einer winzigen Anfrage an die Modell-Info.
    func test(model: String) async throws -> String {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/models/\(model)")!)
        req.timeoutInterval = 30
        try headers(&req, model: model)
        let (_, resp) = try await send(req)
        switch resp {
        case 200: return model
        case 401, 403: throw GeminiError.invalidKey
        default: throw GeminiError.badResponse("Code \(resp)")
        }
    }

    /// Schickt Text + Bilder und gibt den Antworttext zurück.
    func ask(prompt: String, images: [UIImage], model: String) async throws -> String {
        var content: [[String: Any]] = images.compactMap { img in
            guard let jpeg = img.resized(maxSide: 1024).jpegData(compressionQuality: 0.7) else { return nil }
            return ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]]
        }
        content.append(["type": "text", "text": prompt])
        var body: [String: Any] = [
            "model": model,
            "max_tokens": 16000,
            "output_config": ["effort": "low"],
            "messages": [["role": "user", "content": content]]
        ]
        if model.hasPrefix("claude-opus") { body["fallbacks"] = "default" }

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        try headers(&req, model: model)
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, status) = try await send(req)
        switch status {
        case 200: break
        case 401, 403: throw GeminiError.invalidKey
        case 429: throw GeminiError.badResponse("Zu viele Anfragen. Bitte kurz warten.")
        case 529: throw GeminiError.badResponse("Claude ist gerade überlastet. Bitte gleich nochmals versuchen.")
        default: throw GeminiError.badResponse("Code \(status)")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GeminiError.badResponse("Keine Antwort.")
        }
        if (json["stop_reason"] as? String) == "refusal" {
            throw GeminiError.badResponse("Claude hat diese Anfrage abgelehnt.")
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { ($0["type"] as? String) == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw GeminiError.badResponse("Leere Antwort.") }
        return text
    }

    private func send(_ req: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            return (data, (resp as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw GeminiError.network(error.localizedDescription)
        }
    }
}

/// Eine Stelle für alle KI-Aufrufe: nutzt Gemini oder Claude, je nach Einstellung.
enum AIService {
    static func provider(_ s: AppSettings) -> String { s.aiProvider }

    static func hasKey(_ s: AppSettings) -> Bool {
        s.aiProvider == "claude" ? ClaudeClient.shared.hasKey : GeminiClient.shared.hasKey
    }

    static func name(_ s: AppSettings) -> String { s.aiProvider == "claude" ? "Claude" : "Gemini" }

    static func analyzeFood(image: UIImage?, text: String, meal: MealType, settings s: AppSettings) async throws -> FoodAnalysis {
        if s.aiProvider == "claude" {
            let prompt = GeminiClient.prompt(text: text, meal: meal, hasImage: image != nil)
            let answer = try await ClaudeClient.shared.ask(prompt: prompt, images: image.map { [$0] } ?? [], model: s.claudeModel)
            return try decodeJSON(FoodAnalysis.self, from: answer)
        }
        return try await GeminiClient.shared.analyzeFood(image: image, text: text, meal: meal)
    }

    static func ask(prompt: String, images: [UIImage], settings s: AppSettings) async throws -> String {
        if s.aiProvider == "claude" {
            return try await ClaudeClient.shared.ask(prompt: prompt, images: images, model: s.claudeModel)
        }
        return try await GeminiClient.shared.ask(prompt: prompt, images: images)
    }

    /// Holt das JSON-Objekt aus einer Textantwort (auch wenn Code-Zäune drumherum stehen).
    static func decodeJSON<T: Decodable>(_ type: T.Type, from text: String) throws -> T {
        var t = text.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        if let a = t.firstIndex(of: "{"), let b = t.lastIndex(of: "}") { t = String(t[a...b]) }
        guard let data = t.data(using: .utf8), let v = try? JSONDecoder().decode(T.self, from: data) else {
            throw GeminiError.badResponse("Bitte nochmals versuchen.")
        }
        return v
    }
}
