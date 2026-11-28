import Foundation

/// One model OpenRouter offers, for the model picker.
public struct OpenRouterModel: Decodable, Identifiable, Hashable, Sendable {
    /// What the API takes, such as "anthropic/claude-opus-5-5".
    public let id: String
    public let name: String
    /// What a token costs, or nil when OpenRouter doesn't say (as for `openrouter/auto`, whose
    /// price depends on the model it picks).
    public let price: TokenPrice?

    /// Costs nothing to call (OpenRouter's ":free" models, with lower rate limits).
    public var isFree: Bool { price?.isFree ?? false }

    /// Who makes it: "NVIDIA" from "NVIDIA: Nemotron 3.5 Super (free)", or nil when the name
    /// doesn't say.
    public var maker: String? {
        guard let colon = name.range(of: ": ") else { return nil }
        return String(name[..<colon.lowerBound])
    }

    /// The name without its maker or "(free)": "Nemotron 3.5 Super". Free shows as a tag instead.
    public var shortName: String {
        var short = name.range(of: ": ").map { String(name[$0.upperBound...]) } ?? name
        if short.hasSuffix(" (free)") { short.removeLast(" (free)".count) }
        return short
    }

    /// Whether a search finds this model. Every word of the query has to show up in the name or
    /// the id, in any order, and the way people type doesn't matter: case, accents, extra spaces,
    /// "-", "/" or ":" between words, words run together ("gemini3.8") or a decimal comma ("3,8").
    public func matches(_ query: String) -> Bool {
        let words = Self.searchWords(in: query)
        guard !words.isEmpty else { return true }
        let text = Self.searchWords(in: name + " " + id)
        let spaced = text.joined(separator: " ")
        let joined = text.joined()
        return words.allSatisfy { spaced.contains($0) || joined.contains($0) }
    }

    /// Lowercased words, split on anything but letters, digits and the dot in a version number.
    static func searchWords(in text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: ",", with: ".")
        return folded.split { !($0.isLetter || $0.isNumber || $0 == ".") }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".")) }
            .filter { !$0.isEmpty }
    }

    public init(id: String, name: String, price: TokenPrice?) {
        self.id = id
        self.name = name
        self.price = price
    }

    private enum CodingKeys: String, CodingKey { case id, name, pricing }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? id
        let pricing = try container.decodeIfPresent(Pricing.self, forKey: .pricing)
        if let input = pricing?.prompt.flatMap(Double.init), let output = pricing?.completion.flatMap(Double.init),
            input >= 0, output >= 0
        {
            price = TokenPrice(input: input, output: output, cachedInput: pricing?.cacheRead.flatMap(Double.init))
        } else {
            price = nil
        }
    }
}

/// A model's `pricing` in the `/models` response: US dollars per token, as strings.
private struct Pricing: Decodable {
    let prompt: String?, completion: String?
    let cacheRead: String?

    enum CodingKeys: String, CodingKey {
        case prompt, completion
        case cacheRead = "input_cache_read"
    }
}

/// US dollars per token, as OpenRouter lists them.
public struct TokenPrice: Hashable, Sendable {
    public var input: Double
    public var output: Double
    /// Input tokens read from the provider's cache, when they cost less.
    public var cachedInput: Double?

    public init(input: Double, output: Double, cachedInput: Double? = nil) {
        self.input = input
        self.output = output
        self.cachedInput = cachedInput
    }

    public var isFree: Bool { input == 0 && output == 0 }
}

/// The tokens one reply used, every request included (a reply that makes a card takes two).
public struct TokenUsage: Equatable, Sendable {
    public var input: Int
    public var cachedInput: Int
    public var output: Int

    public init(input: Int, cachedInput: Int = 0, output: Int) {
        self.input = input
        self.cachedInput = cachedInput
        self.output = output
    }

    /// In US dollars.
    public func cost(at price: TokenPrice) -> Double {
        let cached = min(cachedInput, input)
        return Double(input - cached) * price.input + Double(cached) * (price.cachedInput ?? price.input)
            + Double(output) * price.output
    }
}

/// Which providers serving a model search the web with their own engine.
public struct SearchSupport: Equatable, Sendable {
    /// Their names, such as "Google" or "OpenAI". Empty when none do.
    public var ownSearch: [String]
    /// Every provider serving it does, so a search never falls back to Exa.
    public var everywhere: Bool

    public init(ownSearch: [String], everywhere: Bool) {
        self.ownSearch = ownSearch
        self.everywhere = everywhere
    }
}

/// The models OpenRouter offers. The list is public: it needs no key.
public enum OpenRouterCatalog {
    /// Lets OpenRouter pick a model for each message.
    public static let auto = OpenRouterModel(id: "openrouter/auto", name: "Auto (OpenRouter picks)", price: nil)

    /// For a model id with no catalog entry at hand: "nemotron-3.5-super" from
    /// "nvidia/nemotron-3.5-super:free".
    public static func shortName(ofID id: String) -> String {
        let model = id.split(separator: "/").last.map(String.init) ?? id
        return model.split(separator: ":").first.map(String.init) ?? model
    }

    /// A model's price, from the list loaded once per launch. Nil when the list doesn't load or
    /// doesn't price the model.
    public static func price(of id: String) async -> TokenPrice? {
        await model(id)?.price
    }

    /// A model from the list loaded once per launch, or nil when it doesn't load or lacks the id.
    public static func model(_ id: String) async -> OpenRouterModel? {
        if id == auto.id { return auto }
        return await cache.models()?.first { $0.id == id }
    }

    private static let cache = Cache()

    private actor Cache {
        /// One load shared by everyone asking at once. A failed load is tried again next time.
        private var loading: Task<[OpenRouterModel]?, Never>?

        func models() async -> [OpenRouterModel]? {
            if let loading, let models = await loading.value { return models }
            let task = Task { try? await OpenRouterCatalog.fetch() }
            loading = task
            return await task.value
        }
    }

    /// Where a model's web search runs: the providers serving it that have their own search engine
    /// (Google for Gemini, OpenAI for GPT). On the others OpenRouter searches with Exa. Nil when the
    /// list doesn't load, and for Auto, whose model changes per message.
    public static func searchSupport(of id: String, session: URLSession = .shared) async -> SearchSupport? {
        guard id != auto.id, let url = URL(string: "https://openrouter.ai/api/v1/models/\(id)/endpoints"),
            let (data, response) = try? await session.data(from: url),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return searchSupport(in: data)
    }

    /// The search support in a `/models/{id}/endpoints` response.
    static func searchSupport(in data: Data) -> SearchSupport? {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
            let endpoints = (object["data"] as? [String: Any])?["endpoints"] as? [[String: Any]]
        else { return nil }
        let searching = endpoints.filter { ($0["native_tools"] as? [String: Any])?["openrouter:web_search"] != nil }
        var own: [String] = []
        for name in searching.compactMap({ $0["provider_name"] as? String }) where !own.contains(name) {
            own.append(name)
        }
        return SearchSupport(ownSearch: own, everywhere: !endpoints.isEmpty && searching.count == endpoints.count)
    }

    public static func fetch(session: URLSession = .shared) async throws -> [OpenRouterModel] {
        let (data, response) = try await session.data(from: URL(string: "https://openrouter.ai/api/v1/models")!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw GeneratorError(message: "OpenRouter's model list didn't load. Try again.")
        }
        return try decode(data)
    }

    /// The models in a `/models` response, by name.
    public static func decode(_ data: Data) throws -> [OpenRouterModel] {
        struct List: Decodable { let data: [OpenRouterModel] }
        return try JSONDecoder().decode(List.self, from: data).data
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
