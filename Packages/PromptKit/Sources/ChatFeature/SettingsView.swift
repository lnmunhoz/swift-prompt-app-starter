import DesignSystem
import Generation
import SwiftUI

/// Who answers, the OpenRouter key and model, a test message, and the theme. The key goes in the
/// Keychain; the rest in UserDefaults, where `ModelSettings.current()` reads it on the next send.
struct SettingsView: View {
    /// The same one the chat uses, so the test message goes to whoever answers in chat.
    let generator: () -> Result<any Generator, GeneratorError>

    @Environment(\.dismiss) private var dismiss
    @AppStorage("scheme") private var scheme = "system"
    @AppStorage(ModelSettings.Saved.choice) private var choice = ModelChoice.automatic
    @AppStorage(ModelSettings.Saved.openRouterModel) private var model = OpenRouterCatalog.auto.id
    @State private var key = KeyStore.openRouterKey
    @State private var test = TestState.idle

    /// A key from Secrets.xcconfig counts too; the field then stays empty.
    private let hasBuiltInKey = ModelSettings.fromBundle().hasOpenRouter

    enum TestState: Equatable {
        case idle, sending
        case answered(from: String, text: String)
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                answererSection
                openRouterSection
                testSection
                Section("Appearance") {
                    Picker("Theme", selection: $scheme) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("done")
                }
            }
            .onChange(of: key) { old, new in
                KeyStore.openRouterKey = new
                // Pasting a key means they want to use it.
                if old.isEmpty, !new.isEmpty { choice = .openRouter }
                test = .idle
            }
            .onChange(of: choice) { test = .idle }
            .onChange(of: model) { test = .idle }
        }
    }

    private var answererSection: some View {
        Section {
            Picker("Who answers", selection: $choice) {
                Text("Automatic").tag(ModelChoice.automatic)
                Text("OpenRouter").tag(ModelChoice.openRouter)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("answerer")
        } header: {
            Text("Who answers")
        } footer: {
            switch choice {
            case .automatic: Text("Apple's on-device model when Apple Intelligence is on: free, private, offline.")
            case .openRouter: Text("Any model on OpenRouter, with your key. OpenRouter bills your account.")
            }
        }
    }

    private var openRouterSection: some View {
        Section {
            HStack {
                SecureField(hasBuiltInKey ? "Set in Secrets.xcconfig" : "API key (sk-or-…)", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("openRouterKey")
                PasteButton(payloadType: String.self) { strings in
                    key = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? key
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
            }
            NavigationLink {
                ModelPicker(selection: $model)
            } label: {
                LabeledContent("Model", value: model)
            }
            .accessibilityIdentifier("model")
            Link("Get a key at openrouter.ai", destination: URL(string: "https://openrouter.ai/keys")!)
        } header: {
            Text("OpenRouter")
        } footer: {
            Text("The key stays in this iPhone's Keychain and is only sent to OpenRouter.")
        }
    }

    private var testSection: some View {
        Section {
            Button("Send a test message", action: sendTest)
                .disabled(test == .sending)
                .accessibilityIdentifier("sendTest")
            switch test {
            case .idle:
                EmptyView()
            case .sending:
                TypingDots()
            case .answered(let from, let text):
                VStack(alignment: .leading, spacing: 4) {
                    Text(from).font(.caption).foregroundStyle(.secondary)
                    Text(text).accessibilityIdentifier("testAnswer")
                }
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("testAnswer")
            }
        } header: {
            Text("Try it")
        } footer: {
            Text("Asks whoever answers in chat to say hello. To talk more, close this and chat.")
        }
    }

    private func sendTest() {
        test = .sending
        Task {
            switch generator() {
            case .failure(let error):
                test = .failed(error.message)
            case .success(let generator):
                do {
                    var answer = ""
                    for try await event in generator.reply(to: [Turn(role: .user, text: "Say hello in five words.")]) {
                        if case .text(let text) = event {
                            answer = text
                            test = .answered(from: generator.name, text: text)
                        }
                    }
                    if answer.isEmpty { test = .failed("No answer came back. Try again.") }
                } catch {
                    test = .failed(error.localizedDescription)
                }
            }
        }
    }
}

/// OpenRouter's whole catalog, searchable, with the free models marked.
struct ModelPicker: View {
    @Binding var selection: String

    @Environment(\.dismiss) private var dismiss
    @State private var models: [OpenRouterModel] = []
    @State private var failure: String?
    @State private var query = ""
    @State private var freeOnly = false

    private var shown: [OpenRouterModel] {
        let all = (query.isEmpty && !freeOnly ? [OpenRouterCatalog.auto] : []) + models
        return all.filter { model in
            (!freeOnly || model.isFree)
                && (query.isEmpty || model.name.localizedCaseInsensitiveContains(query)
                    || model.id.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        List(shown) { model in
            Button {
                selection = model.id
                dismiss()
            } label: {
                ModelRow(model: model, isSelected: model.id == selection)
            }
            .accessibilityIdentifier("modelRow")
        }
        .overlay { emptyState }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search models")
        .navigationTitle("Model")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle("Free only", isOn: $freeOnly)
                    .toggleStyle(.button)
            }
        }
        .task { await load() }
    }

    @ViewBuilder private var emptyState: some View {
        if let failure, models.isEmpty {
            ContentUnavailableView {
                Label("No models", systemImage: "wifi.slash")
            } description: {
                Text(failure)
            } actions: {
                Button("Try again") { Task { await load() } }
            }
        } else if models.isEmpty {
            ProgressView()
        } else if shown.isEmpty {
            ContentUnavailableView.search(text: query)
        }
    }

    private func load() async {
        failure = nil
        do {
            models = try await OpenRouterCatalog.fetch()
        } catch {
            failure = (error as? GeneratorError)?.message ?? "OpenRouter needs the internet. Check the connection."
        }
    }
}

private struct ModelRow: View {
    let model: OpenRouterModel
    let isSelected: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name).foregroundStyle(.primary)
                Text(model.id).font(.caption).foregroundStyle(.secondary)
                if let price = model.price, !price.isFree {
                    Text(CostText.perMillion(input: price.input, output: price.output))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            if model.isFree {
                Text("Free")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: .capsule)
            }
            if isSelected {
                Image(systemName: "checkmark").foregroundStyle(.primary)
            }
        }
        .contentShape(.rect)
    }
}
