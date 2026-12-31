import Foundation

/// The chosen provider, and the chosen model for each provider. Holds no secrets.
@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()
    private let defaults = UserDefaults.standard

    @Published var provider: ProviderID {
        didSet { defaults.set(provider.rawValue, forKey: "provider") }
    }

    private init() {
        provider = defaults.string(forKey: "provider").flatMap(ProviderID.init) ?? .claude
    }

    func model(for provider: ProviderID) -> AIModel? {
        guard let id = defaults.string(forKey: "model.\(provider.rawValue)") else {
            return provider.defaultModel
        }
        return AIModel(id: id, name: defaults.string(forKey: "modelName.\(provider.rawValue)") ?? id)
    }

    func setModel(_ model: AIModel, for provider: ProviderID) {
        objectWillChange.send()
        defaults.set(model.id, forKey: "model.\(provider.rawValue)")
        defaults.set(model.name, forKey: "modelName.\(provider.rawValue)")
    }

    /// Sends the text to the chosen provider. Called only after a click or the shortcut.
    func enhance(_ text: String) async throws -> String {
        guard text.count <= EnhancementPrompt.maxCharacters else { throw ProviderError.textTooLong }
        let key = provider.needsKey ? KeychainStore.key(for: provider) ?? "" : ""
        if provider.needsKey && key.isEmpty { throw ProviderError.missingKey(provider.name) }
        guard let model = model(for: provider) else { throw ProviderError.noModel }
        let reply = try await provider.provider.enhance(text, model: model.id, key: key)
        return try EnhancementPrompt.extract(from: reply)
    }
}
