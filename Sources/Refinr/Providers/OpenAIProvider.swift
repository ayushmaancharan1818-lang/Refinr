import Foundation

/// OpenAI Responses API: https://developers.openai.com/api/docs/guides/text
struct OpenAIProvider: AIProvider {
    private let base = "https://api.openai.com/v1"

    func models(key: String) async throws -> [AIModel] {
        let json = try await HTTPClient.get(
            "\(base)/models", headers: ["Authorization": "Bearer \(key)"]
        )
        return (json["data"] as? [JSON] ?? []).compactMap { $0["id"] as? String }
            .filter(Self.writesText).sorted(by: >).map { AIModel(id: $0, name: $0) }
    }

    /// The list also has image, speech and embedding models, with nothing to tell them apart but the name.
    static func writesText(_ id: String) -> Bool {
        let isChat = id.hasPrefix("gpt-") || id.range(of: "^o[0-9]", options: .regularExpression) != nil
        let others = ["image", "audio", "realtime", "live", "tts", "transcribe", "search", "instruct", "codex"]
        return isChat && !others.contains(where: id.contains)
    }

    func enhance(_ text: String, model: String, key: String) async throws -> String {
        try Self.reply(from: await HTTPClient.post(
            "\(base)/responses", headers: ["Authorization": "Bearer \(key)"], body: [
                "model": model,
                "instructions": EnhancementPrompt.system,
                "input": EnhancementPrompt.userMessage(for: text),
                "max_output_tokens": 16_000,
                "store": false, // Otherwise OpenAI keeps the reply for at least 30 days.
            ]
        ))
    }

    static func reply(from json: JSON) throws -> String {
        let parts = (json["output"] as? [JSON] ?? [])
            .filter { $0["type"] as? String == "message" }
            .flatMap { $0["content"] as? [JSON] ?? [] }
        if parts.contains(where: { $0["type"] as? String == "refusal" }) { throw ProviderError.refused }
        if json["status"] as? String == "incomplete" {
            let reason = (json["incomplete_details"] as? JSON)?["reason"] as? String
            throw reason == "content_filter" ? ProviderError.refused : ProviderError.replyTooLong
        }
        return parts.filter { $0["type"] as? String == "output_text" }
            .compactMap { $0["text"] as? String }.joined()
    }
}
