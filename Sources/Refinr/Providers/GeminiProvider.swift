import Foundation

/// Gemini API: https://aistudio.google.com/api-reference/generate-content
struct GeminiProvider: AIProvider {
    private let base = "https://generativelanguage.googleapis.com/v1beta"

    func models(key: String) async throws -> [AIModel] {
        let json = try await HTTPClient.get(
            "\(base)/models?pageSize=1000", headers: ["x-goog-api-key": key]
        )
        return Self.models(from: json)
    }

    static func models(from json: JSON) -> [AIModel] {
        (json["models"] as? [JSON] ?? []).compactMap { model in
            let methods = model["supportedGenerationMethods"] as? [String] ?? []
            guard let name = model["name"] as? String, methods.contains("generateContent") else { return nil }
            let id = name.replacingOccurrences(of: "models/", with: "")
            let others = ["image", "tts", "audio", "embedding", "robotics", "computer-use"]
            guard !others.contains(where: id.contains) else { return nil }
            return AIModel(id: id, name: model["displayName"] as? String ?? id)
        }
    }

    func enhance(_ text: String, model: String, key: String) async throws -> String {
        var body: JSON = [
            "systemInstruction": ["parts": [["text": EnhancementPrompt.system]]],
            "contents": [["role": "user", "parts": [["text": EnhancementPrompt.userMessage(for: text)]]]],
        ]
        let url = "\(base)/models/\(model):generateContent"
        let headers = ["x-goog-api-key": key]
        guard Self.canThinkLess(model) else {
            return try Self.reply(from: await HTTPClient.post(url, headers: headers, body: body))
        }
        // Rewriting a prompt doesn't need long thinking, which makes people wait.
        body["generationConfig"] = ["thinkingConfig": ["thinkingLevel": "LOW"]]
        do {
            return try Self.reply(from: await HTTPClient.post(url, headers: headers, body: body))
        } catch ProviderError.other {
            // A model that doesn't accept the setting returns an error, so try without it.
            body["generationConfig"] = nil
            return try Self.reply(from: await HTTPClient.post(url, headers: headers, body: body))
        }
    }

    /// Thinking levels arrived with Gemini 3. Older models return an error.
    static func canThinkLess(_ model: String) -> Bool {
        model.hasPrefix("gemini-") && !model.hasPrefix("gemini-1") && !model.hasPrefix("gemini-2")
    }

    static func reply(from json: JSON) throws -> String {
        if (json["promptFeedback"] as? JSON)?["blockReason"] != nil { throw ProviderError.refused }
        guard let candidate = (json["candidates"] as? [JSON])?.first else { throw ProviderError.emptyReply }
        switch candidate["finishReason"] as? String {
        case "MAX_TOKENS": throw ProviderError.replyTooLong
        case "SAFETY", "RECITATION", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII": throw ProviderError.refused
        default: break
        }
        let parts = (candidate["content"] as? JSON)?["parts"] as? [JSON] ?? []
        return parts.filter { $0["thought"] as? Bool != true }
            .compactMap { $0["text"] as? String }.joined()
    }
}
