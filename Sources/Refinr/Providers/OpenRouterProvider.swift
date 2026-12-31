import Foundation

/// OpenRouter: https://openrouter.ai/docs/api-reference/overview
struct OpenRouterProvider: AIProvider {
    private let base = "https://openrouter.ai/api/v1"

    func models(key: String) async throws -> [AIModel] {
        // The model list is public, so check the key separately.
        if !key.isEmpty {
            _ = try await HTTPClient.get("\(base)/key", headers: ["Authorization": "Bearer \(key)"])
        }
        return Self.models(from: try await HTTPClient.get("\(base)/models", headers: [:]))
    }

    static func models(from json: JSON) -> [AIModel] {
        (json["data"] as? [JSON] ?? []).compactMap { model in
            let outputs = (model["architecture"] as? JSON)?["output_modalities"] as? [String] ?? ["text"]
            guard let id = model["id"] as? String, outputs.contains("text") else { return nil }
            return AIModel(id: id, name: model["name"] as? String ?? id)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func enhance(_ text: String, model: String, key: String) async throws -> String {
        do {
            return try await send(text, model: model, key: key)
        } catch ProviderError.rateLimit where model.hasSuffix(":free") {
            // Either the user's daily allowance is gone, or the model is full for everyone.
            let account = try? await HTTPClient.get("\(base)/key", headers: ["Authorization": "Bearer \(key)"])
            throw Self.freeModelError(account: account ?? [:])
        }
    }

    static func freeModelError(account: JSON) -> ProviderError {
        let daily = (account["data"] as? JSON)?["free_model_daily_requests"] as? JSON
        guard let remaining = daily?["remaining"] as? Int else { return .freeModelBusy }
        return remaining > 0 ? .freeModelBusy : .freeLimitReached
    }

    private func send(_ text: String, model: String, key: String) async throws -> String {
        try Self.reply(from: await HTTPClient.post(
            "\(base)/chat/completions", headers: ["Authorization": "Bearer \(key)"], body: [
                "model": model,
                "messages": [
                    ["role": "system", "content": EnhancementPrompt.system],
                    ["role": "user", "content": EnhancementPrompt.userMessage(for: text)],
                ],
            ]
        ))
    }

    static func reply(from json: JSON) throws -> String {
        let choice = (json["choices"] as? [JSON])?.first ?? [:]
        // OpenRouter can report an error inside a successful reply.
        if let error = json["error"] as? JSON ?? choice["error"] as? JSON {
            throw HTTPClient.error(status: error["code"] as? Int ?? 500, json: ["error": error])
        }
        switch choice["finish_reason"] as? String {
        case "length": throw ProviderError.replyTooLong
        case "content_filter": throw ProviderError.refused
        default: return (choice["message"] as? JSON)?["content"] as? String ?? ""
        }
    }
}
