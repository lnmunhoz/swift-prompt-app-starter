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

/// The models OpenRouter offers. The list is public: it needs no key.
public enum OpenRouterCatalog {
    /// Lets OpenRouter pick a model for each message.
    public static let auto = OpenRouterModel(id: "openrouter/auto", name: "Auto (OpenRouter picks)", price: nil)

    /// A model's price, from the list loaded once per launch. Nil when the list doesn't load or
    /// doesn't price the model.
    public static func price(of id: String) async -> TokenPrice? {
        await cache.models()?.first { $0.id == id }?.price
    }

    private static let cache = Cache()

    private actor Cache {
        private var loaded: [OpenRouterModel]?

        func models() async -> [OpenRouterModel]? {
            if loaded == nil { loaded = try? await OpenRouterCatalog.fetch() }
            return loaded
        }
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
