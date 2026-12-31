import Foundation

/// Claude API: https://platform.claude.com/docs/en/api/messages
struct ClaudeProvider: AIProvider {
    private let base = "https://api.anthropic.com/v1"

    private func headers(_ key: String) -> [String: String] {
        ["x-api-key": key, "anthropic-version": "2026-10-21"]
    }

    func models(key: String) async throws -> [AIModel] {
        let json = try await HTTPClient.get("\(base)/models?limit=1000", headers: headers(key))
        return (json["data"] as? [JSON] ?? []).compactMap { model in
            guard let id = model["id"] as? String else { return nil }
            return AIModel(id: id, name: model["display_name"] as? String ?? id)
        }
    }

    func enhance(_ text: String, model: String, key: String) async throws -> String {
        try Self.reply(from: await HTTPClient.post("\(base)/messages", headers: headers(key), body: [
            "model": model,
            "max_tokens": 16_000,
            "system": EnhancementPrompt.system,
            "messages": [["role": "user", "content": EnhancementPrompt.userMessage(for: text)]],
        ]))
    }

    static func reply(from json: JSON) throws -> String {
        switch json["stop_reason"] as? String {
        case "refusal": throw ProviderError.refused
        case "max_tokens", "model_context_window_exceeded": throw ProviderError.replyTooLong
        default: break
        }
        // Thinking arrives as separate blocks, so keep only the text.
        let blocks = json["content"] as? [JSON] ?? []
        return blocks.filter { $0["type"] as? String == "text" }
            .compactMap { $0["text"] as? String }.joined()
    }
}
