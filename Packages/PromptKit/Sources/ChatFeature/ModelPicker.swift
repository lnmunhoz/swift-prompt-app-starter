import DesignSystem
import Generation
import SwiftUI

/// Who answers: OpenRouter's whole catalog, searchable, with free models tagged, and from the chat
/// also Apple's on-device model. Picking a model saves it and switches the chat to OpenRouter.
/// Starred models show first, in their own section.
struct ModelPicker: View {
    /// Adds the on-device choice on top. The Settings screen has its own switch for that.
    var showsOnDevice = false

    @Environment(\.dismiss) private var dismiss
    @AppStorage(ModelSettings.Saved.choice) private var choice = ModelChoice.automatic
    @AppStorage(ModelSettings.Saved.openRouterModel) private var selection = OpenRouterCatalog.auto.id
    @AppStorage(ModelSettings.Saved.favoriteModels) private var favoritesText = ""
    @AppStorage(ModelSettings.Saved.webSearch) private var webSearch = false
    @State private var searchSupport: SearchSupport?
    @State private var models: [OpenRouterModel] = []
    @State private var failure: String?
    @State private var query = ""
    @State private var freeOnly = false

    private var isFiltering: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty || freeOnly }

    private var shown: [OpenRouterModel] {
        models.filter { (!freeOnly || $0.isFree) && $0.matches(query) }
    }

    private var favorites: [String] { favoritesText.split(separator: "\n").map(String.init) }

    /// Starred models that pass the search and filter, in the order they were starred.
    private var shownFavorites: [OpenRouterModel] {
        let byID = Dictionary(shown.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return favorites.compactMap { byID[$0] }
    }

    private var hasKey: Bool { !KeyStore.openRouterKey.isEmpty || ModelSettings.fromBundle().hasOpenRouter }

    var body: some View {
        List {
            if !isFiltering, !showsOnDevice || choice == .openRouter {
                Section {
                    Toggle(isOn: $webSearch) {
                        Label("Search the web", systemImage: "globe")
                    }
                    // The app's tint is the text colour: a white switch would hide its white knob.
                    .tint(.green)
                    .accessibilityIdentifier("webSearch")
                } footer: {
                    Text(webSearchNote)
                }
            }
            if !shownFavorites.isEmpty {
                Section("Favorites") {
                    ForEach(shownFavorites) { catalogRow($0) }
                }
            }
            if showsOnDevice, !isFiltering {
                Section("On this iPhone") {
                    row(
                        title: "Automatic", detail: "Apple's on-device model. Free.",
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
                ForEach(shown.filter { !favorites.contains($0.id) }) { catalogRow($0) }
            } header: {
                Text("OpenRouter")
            } footer: {
                if !hasKey { Text("Paste your OpenRouter key in Settings to use these.") }
            }
        }
        .animation(.smooth(duration: 0.25), value: favoritesText)
        .overlay { emptyState }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search models")
        // Model names aren't words: autocorrect would turn "gpt" into "got".
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .navigationTitle("Model")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle("Free only", isOn: $freeOnly)
                    .toggleStyle(.button)
            }
        }
        .task { await load() }
        .task(id: selection) {
            searchSupport = nil
            searchSupport = await OpenRouterCatalog.searchSupport(of: selection)
        }
    }

    /// How the picked model searches, and that searching costs extra.
    private var webSearchNote: String {
        let fee = "Each search costs a little extra; the reply's cost includes it."
        let name = models.first { $0.id == selection }?.shortName ?? OpenRouterCatalog.shortName(ofID: selection)
        guard let support = searchSupport else {
            return "The model searches when a question needs it. \(fee)"
        }
        let providers = support.ownSearch.formatted(.list(type: .or))
        if support.everywhere {
            return "\(name) searches with \(providers)’s own search when a question needs it. \(fee)"
        }
        if support.ownSearch.isEmpty {
            return "\(name) has no search of its own, so OpenRouter searches with Exa (about $0.007 a search)."
        }
        return "\(name) uses \(providers)’s own search when OpenRouter sends it there, and Exa (about $0.007 a "
            + "search) elsewhere."
    }

    private func isPicked(_ id: String) -> Bool {
        (!showsOnDevice || choice == .openRouter) && id == selection
    }

    private func pick(_ id: String) {
        selection = id
        choice = .openRouter
    }

    private func toggleFavorite(_ id: String) {
        var starred = favorites
        if let index = starred.firstIndex(of: id) { starred.remove(at: index) } else { starred.append(id) }
        favoritesText = starred.joined(separator: "\n")
    }

    private func catalogRow(_ model: OpenRouterModel) -> some View {
        row(
            title: model.shortName, detail: detail(of: model), icon: .letter(model.maker ?? model.name),
            isFree: model.isFree, isSelected: isPicked(model.id), isStarred: favorites.contains(model.id),
            onStar: { toggleFavorite(model.id) }, action: { pick(model.id) })
    }

    private func detail(of model: OpenRouterModel) -> String {
        let price = model.price.flatMap { $0.isFree ? nil : CostText.perMillion(input: $0.input, output: $0.output) }
        return [model.maker, price].compactMap(\.self).joined(separator: " · ")
    }

    /// A row that picks its model. Catalog rows also have a star, a separate tap target on the
    /// right, and a swipe to star or unstar.
    private func row(
        title: String, detail: String, icon: ModelIcon, isFree: Bool = false, isSelected: Bool,
        isStarred: Bool = false, onStar: (() -> Void)? = nil, action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 4) {
            Button {
                action()
                dismiss()
            } label: {
                ModelRow(title: title, detail: detail, icon: icon, isFree: isFree, isSelected: isSelected)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("modelRow")
            if let onStar {
                Button(
                    isStarred ? "Remove from favorites" : "Add to favorites", systemImage: isStarred ? "star.fill" : "star",
                    action: onStar
                )
                .labelStyle(.iconOnly)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isStarred ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                .frame(width: 32, height: 34)
                .contentShape(.rect)
                .buttonStyle(.borderless)
                .sensoryFeedback(.selection, trigger: isStarred)
                .accessibilityIdentifier("star")
            }
        }
        .swipeActions(edge: .leading) {
            if let onStar {
                Button(isStarred ? "Unstar" : "Star", systemImage: isStarred ? "star.slash" : "star", action: onStar)
                    .tint(.gray)
            }
        }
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
