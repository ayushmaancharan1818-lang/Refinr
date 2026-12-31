import SwiftUI

@MainActor
final class ProviderSettingsModel: ObservableObject {
    enum Status: Equatable { case idle, checking, ready, problem(String) }

    @Published private(set) var models: [AIModel] = []
    @Published private(set) var status = Status.idle
    @Published private(set) var hasKey = false
    @Published var newKey = ""
    private var task: Task<Void, Never>?

    /// Checks the provider's setup and loads its models. Never sends any of the user's text.
    func load(_ provider: ProviderID) {
        task?.cancel()
        models = []
        newKey = ""
        hasKey = provider.needsKey && KeychainStore.hasKey(for: provider)
        // OpenRouter's list is public, so it can be browsed before adding a key.
        guard hasKey || !provider.needsKey || provider == .openRouter else {
            status = .idle
            return
        }
        status = .checking
        task = Task {
            let key = hasKey ? KeychainStore.key(for: provider) ?? "" : ""
            do {
                let models = try await provider.provider.models(key: key)
                guard !Task.isCancelled else { return }
                self.models = models
                status = hasKey || !provider.needsKey ? .ready : .idle
            } catch {
                guard !Task.isCancelled else { return }
                status = .problem(error.localizedDescription)
            }
        }
    }

    func saveKey(for provider: ProviderID) {
        let key = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        guard KeychainStore.save(key, for: provider) else {
            status = .problem("Couldn't save the key to your Keychain.")
            return
        }
        load(provider)
    }

    func removeKey(for provider: ProviderID) {
        KeychainStore.delete(for: provider)
        load(provider)
    }
}

struct ProviderSettings: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var model: ProviderSettingsModel
    @State private var isChoosingModel = false

    private var provider: ProviderID { preferences.provider }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row("Provider") {
                Picker("Provider", selection: $preferences.provider) {
                    ForEach(ProviderID.allCases) { Text($0.name).tag($0) }
                }
                .labelsHidden()
            }
            if provider.needsKey { row("API key") { keyField } }
            row("Model") { modelButton }
            statusLine
            Text(provider.privacyNote)
                .font(.system(size: 11))
                .foregroundColor(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: preferences.provider) { model.load($0) }
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.secondaryText)
                .frame(width: 60, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
        .frame(minHeight: 24)
    }

    @ViewBuilder private var keyField: some View {
        if model.hasKey {
            Text("Saved in Keychain").font(.system(size: 12)).foregroundColor(Theme.text)
            Button("Remove") { model.removeKey(for: provider) }.buttonStyle(LinkStyle())
        } else {
            SecureField("Paste your key", text: $model.newKey)
                .textFieldStyle(.roundedBorder)
                .onSubmit { model.saveKey(for: provider) }
            Button("Save") { model.saveKey(for: provider) }
                .buttonStyle(LinkStyle())
                .disabled(model.newKey.isEmpty)
            if let page = provider.keyPage {
                Button("Get a key") { NSWorkspace.shared.open(page) }.buttonStyle(LinkStyle())
            }
        }
    }

    private var modelButton: some View {
        Button {
            isChoosingModel = true
        } label: {
            HStack(spacing: 5) {
                Text(preferences.model(for: provider)?.name ?? "Choose a model").lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
        }
        .buttonStyle(LinkStyle())
        .disabled(model.models.isEmpty)
        .popover(isPresented: $isChoosingModel, arrowEdge: .bottom) {
            ModelList(models: model.models, selected: preferences.model(for: provider)?.id) {
                preferences.setModel($0, for: provider)
                isChoosingModel = false
            }
        }
    }

    @ViewBuilder private var statusLine: some View {
        switch model.status {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Checking…")
            }
            .font(.system(size: 12))
            .foregroundColor(Theme.secondaryText)
        case .ready:
            Label("Ready", systemImage: "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundColor(Theme.accent)
        case .problem(let message):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label(message, systemImage: "exclamationmark.circle")
                    .foregroundColor(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Check Again") { model.load(provider) }.buttonStyle(LinkStyle())
            }
            .font(.system(size: 12))
        }
    }
}

struct ModelList: View {
    let models: [AIModel]
    let selected: String?
    let choose: (AIModel) -> Void
    @State private var search = ""

    private var matches: [AIModel] { Self.filter(models, by: search) }

    /// Every word has to appear somewhere in the name or ID.
    static func filter(_ models: [AIModel], by search: String) -> [AIModel] {
        let words = search.split(separator: " ")
        return models.filter { model in
            words.allSatisfy { "\(model.name) \(model.id)".localizedCaseInsensitiveContains($0) }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            if models.count > 8 {
                TextField("Search \(models.count) models", text: $search).textFieldStyle(.roundedBorder)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(matches) { model in
                        Button { choose(model) } label: { label(for: model) }.buttonStyle(.plain)
                    }
                }
            }
            .frame(height: min(CGFloat(max(models.count, 1)) * 38, 280))
            .overlay {
                if matches.isEmpty { Text("No matches").foregroundColor(Theme.secondaryText) }
            }
        }
        .font(.system(size: 12))
        .padding(10)
        .frame(width: 320)
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }

    private func label(for model: AIModel) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.name).foregroundColor(Theme.text)
                if model.name != model.id {
                    Text(model.id).font(.system(size: 10)).foregroundColor(Theme.secondaryText)
                }
            }
            .lineLimit(1)
            Spacer()
            if model.id == selected {
                Image(systemName: "checkmark").foregroundColor(Theme.accent)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 38)
        .contentShape(Rectangle())
    }
}

struct LinkStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12))
            .foregroundColor(isEnabled ? Theme.accent : Theme.secondaryText)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}
