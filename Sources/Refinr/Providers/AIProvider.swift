import Foundation

/// One AI service. Each provider lives in its own file in this folder.
protocol AIProvider {
    /// The models the user can choose from. Also checks that the key works.
    func models(key: String) async throws -> [AIModel]
    /// Sends `text` to the service and returns its raw reply. See `EnhancementPrompt.extract`.
    func enhance(_ text: String, model: String, key: String) async throws -> String
}

struct AIModel: Identifiable, Equatable {
    let id: String
    let name: String
}

enum ProviderID: String, CaseIterable, Identifiable {
    case claude, openAI, gemini, openRouter, claudeCode

    var id: String { rawValue }

    var name: String {
        switch self {
        case .claude: return "Claude"
        case .openAI: return "OpenAI"
        case .gemini: return "Google Gemini"
        case .openRouter: return "OpenRouter"
        case .claudeCode: return "Claude Code (Beta)"
        }
    }

    var provider: AIProvider {
        switch self {
        case .claude: return ClaudeProvider()
        case .openAI: return OpenAIProvider()
        case .gemini: return GeminiProvider()
        case .openRouter: return OpenRouterProvider()
        case .claudeCode: return ClaudeCodeProvider()
        }
    }

    var needsKey: Bool { self != .claudeCode }

    /// Used until the user picks a model. OpenRouter has no default: the choice is the user's.
    var defaultModel: AIModel? {
        switch self {
        case .claude: return AIModel(id: "claude-opus-5-6", name: "Claude Opus 5.6")
        case .openAI: return AIModel(id: "gpt-6.2-sol", name: "gpt-6.2-sol")
        case .gemini: return AIModel(id: "gemini-3.5-flash-lite", name: "Gemini 3.5 Flash-Lite")
        case .openRouter: return nil
        case .claudeCode: return AIModel(id: "sonnet", name: "Sonnet")
        }
    }

    var keyPage: URL? {
        switch self {
        case .claude: return URL(string: "https://platform.claude.com/settings/keys")
        case .openAI: return URL(string: "https://platform.openai.com/api-keys")
        case .gemini: return URL(string: "https://aistudio.google.com/apikey")
        case .openRouter: return URL(string: "https://openrouter.ai/settings/keys")
        case .claudeCode: return nil
        }
    }

    var privacyNote: String {
        switch self {
        case .claude: return "Text you enhance is sent to Anthropic."
        case .openAI: return "Text you enhance is sent to OpenAI."
        case .gemini: return "Text you enhance is sent to Google. On the free tier, Google may use it "
            + "to improve its products, and people may review it."
        case .openRouter: return "Text you enhance is sent to OpenRouter and the company running "
            + "the model you choose."
        case .claudeCode: return "Runs the Claude Code installed on this Mac, using the account it's "
            + "signed in to. Text you enhance is sent to Anthropic."
        }
    }
}

enum ProviderError: LocalizedError, Equatable {
    case notSetUp(String), missingKey(String), wrongKey, noModel, modelUnavailable
    case rateLimit, usageLimit, freeModelBusy, freeLimitReached, noInternet, timedOut, refused, textTooLong, replyTooLong, emptyReply, notRewritten
    case other(String)

    var errorDescription: String? {
        switch self {
        case .notSetUp(let detail): return "Not set up. \(detail)"
        case .missingKey(let name): return "Add your \(name) API key in Settings."
        case .wrongKey: return "This API key wasn't accepted. Check it in Settings."
        case .noModel: return "Choose a model in Settings."
        case .modelUnavailable: return "This model isn't available to you. Choose another in Settings."
        case .rateLimit: return "Too many requests. Wait a moment and try again."
        case .usageLimit: return "You've reached your usage limit or run out of credit."
        case .freeModelBusy:
            return "This free model is busy. Try again later, or choose another in Settings."
        case .freeLimitReached:
            return "You've used today's free OpenRouter requests. Choose a paid model in Settings, "
                + "or wait until they reset at midnight UTC."
        case .noInternet: return "No internet connection."
        case .timedOut: return "The AI took too long to reply. Try again, or choose a faster model in Settings."
        case .refused: return "The AI declined to rewrite this text."
        case .textTooLong: return "The selected text is too long. Select a shorter part."
        case .replyTooLong: return "The reply was cut off. Select a shorter part."
        case .emptyReply: return "The AI sent back an empty reply. Try again."
        case .notRewritten: return "The AI sent a comment instead of a rewritten prompt. Try again."
        case .other(let message): return message
        }
    }

    var isFixedInSettings: Bool {
        switch self {
        case .notSetUp, .missingKey, .wrongKey, .noModel, .modelUnavailable, .freeModelBusy, .freeLimitReached:
            return true
        default: return false
        }
    }
}
