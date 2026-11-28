import DesignSystem
import Generation
import SwiftUI

/// Who answers: OpenRouter's whole catalog, searchable, with free models tagged, and from the chat
/// also Apple's on-device model. Picking a model saves it and switches the chat to OpenRouter.
struct ModelPicker: View {
    /// Adds the on-device choice on top. The Settings screen has its own switch for that.
    var showsOnDevice = false

    @Environment(\.dismiss) private var dismiss
    @AppStorage(ModelSettings.Saved.choice) private var choice = ModelChoice.automatic
    @AppStorage(ModelSettings.Saved.openRouterModel) private var selection = OpenRouterCatalog.auto.id
    @State private var models: [OpenRouterModel] = []
    @State private var failure: String?
    @State private var query = ""
    @State private var freeOnly = false

    private var isFiltering: Bool { !query.isEmpty || freeOnly }

    private var shown: [OpenRouterModel] {
        models.filter { model in
            (!freeOnly || model.isFree)
                && (query.isEmpty || model.name.localizedCaseInsensitiveContains(query)
                    || model.id.localizedCaseInsensitiveContains(query))
        }
    }

    private var hasKey: Bool { !KeyStore.openRouterKey.isEmpty || ModelSettings.fromBundle().hasOpenRouter }

    var body: some View {
        List {
            if showsOnDevice, !isFiltering {
                Section("On this iPhone") {
                    row(
                        title: "Automatic", detail: "Apple's on-device model. Free and private.",
                        icon: .symbol("iphone"), isSelected: choice == .automatic
                    ) { choice = .automatic }
                }
            }
            Section {
                if !isFiltering {
                    row(
                        title: "Auto", detail: "OpenRouter picks a model for each message",
                        icon: .symbol("wand.and.stars"), isSelected: isPicked(OpenRouterCatalog.auto.id)
                    ) { pick(OpenRouterCatalog.auto.id) }
                }
                ForEach(shown) { model in
                    row(
                        title: model.shortName, detail: detail(of: model), icon: .letter(model.maker ?? model.name),
                        isFree: model.isFree, isSelected: isPicked(model.id)
                    ) { pick(model.id) }
                }
            } header: {
                Text("OpenRouter")
            } footer: {
                if !hasKey { Text("Paste your OpenRouter key in Settings to use these.") }
            }
        }
        .overlay { emptyState }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search models")
        .navigationTitle("Model")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle("Free only", isOn: $freeOnly)
                    .toggleStyle(.button)
            }
        }
        .task { await load() }
    }

    private func isPicked(_ id: String) -> Bool {
        (!showsOnDevice || choice == .openRouter) && id == selection
    }

    private func pick(_ id: String) {
        selection = id
        choice = .openRouter
    }

    private func detail(of model: OpenRouterModel) -> String {
        let price = model.price.flatMap { $0.isFree ? nil : CostText.perMillion(input: $0.input, output: $0.output) }
        return [model.maker, price].compactMap(\.self).joined(separator: " · ")
    }

    private func row(
        title: String, detail: String, icon: ModelIcon, isFree: Bool = false, isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            ModelRow(title: title, detail: detail, icon: icon, isFree: isFree, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("modelRow")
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
        } else if shown.isEmpty, isFiltering {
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

/// The picker as a sheet over the chat, opened from the model chip under a reply.
struct ModelSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ModelPicker(showsOnDevice: true)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

enum ModelIcon {
    case symbol(String)
    /// The maker's first letter, for catalog models.
    case letter(String)
}

private struct ModelRow: View {
    let title: String
    let detail: String
    let icon: ModelIcon
    let isFree: Bool
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Group {
                switch icon {
                case .symbol(let name): Image(systemName: name).font(.system(size: 15, weight: .medium))
                case .letter(let word):
                    Text(word.prefix(1).uppercased()).font(.system(size: 15, weight: .semibold, design: .rounded))
                }
            }
            .foregroundStyle(.secondary)
            .frame(width: 34, height: 34)
            .background(.primary.opacity(0.07), in: .rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.body.weight(.medium)).lineLimit(1)
                    if isFree {
                        Text("Free")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(.primary.opacity(0.08), in: .capsule)
                    }
                }
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if isSelected {
                Image(systemName: "checkmark").font(.body.weight(.semibold))
            }
        }
        .contentShape(.rect)
    }
}
