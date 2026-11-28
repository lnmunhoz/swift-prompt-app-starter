import Foundation

/// One model OpenRouter offers, for the model picker.
public struct OpenRouterModel: Decodable, Identifiable, Hashable, Sendable {
    /// What the API takes, such as "anthropic/claude-opus-5-5".
    public let id: String
    public let name: String
    /// Costs nothing to call (OpenRouter's ":free" models, with lower rate limits).
    public let isFree: Bool

    public init(id: String, name: String, isFree: Bool) {
        self.id = id
        self.name = name
        self.isFree = isFree
    }

    private enum CodingKeys: String, CodingKey { case id, name, pricing }
    private struct Pricing: Decodable { let prompt: String?, completion: String? }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? id
        let pricing = try container.decodeIfPresent(Pricing.self, forKey: .pricing)
        isFree = pricing.map { Double($0.prompt ?? "") == 0 && Double($0.completion ?? "") == 0 } ?? false
    }
}

/// The models OpenRouter offers. The list is public: it needs no key.
public enum OpenRouterCatalog {
    /// Lets OpenRouter pick a model for each message.
    public static let auto = OpenRouterModel(id: "openrouter/auto", name: "Auto (OpenRouter picks)", isFree: false)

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
