import AnyLanguageModel
import Foundation

/// The rich reply an app can give, such as a note, a recipe or a workout. The app defines one
/// type that conforms to this (see `PromptApp/Card/Card.swift`). Every model fills it through a
/// tool whose arguments are the card's `@Generable` fields, so there's no separate JSON schema.
///
/// Conform in an extension, not on the struct: AnyLanguageModel's `@Generable` reads every
/// property in the struct's body, static and computed ones too, as a field for the model to fill.
public protocol CardContent: Generable, Codable, Equatable, Sendable {
    /// What one card is called in messages to the person, such as "note".
    static var kindName: String { get }
    /// The tool the model calls to make a card, such as "makeNote".
    static var toolName: String { get }
    /// When the model should call the tool, and when it shouldn't.
    static var toolDescription: String { get }
    /// A card to show in previews, and the one the echo model makes.
    static var example: Self { get }
    /// A few words that stand for the card in the conversation history, such as its title.
    var summary: String { get }
}

/// A card with its type erased, so the chat, the store and the events don't need to know the
/// app's card type. The app turns it back into its own card with `decode(as:)`.
public struct CardPayload: Codable, Equatable, Sendable {
    public var kindName: String
    public var summary: String
    public var json: Data

    public init<Card: CardContent>(_ card: Card) {
        kindName = Card.kindName
        summary = card.summary
        json = (try? JSONEncoder().encode(card)) ?? Data()
    }

    public func decode<Card: CardContent>(as type: Card.Type = Card.self) -> Card? {
        try? JSONDecoder().decode(type, from: json)
    }
}

/// The tool a model calls to make a card. The card goes straight to the thread; the model gets a
/// short reply telling it what to say.
struct CardTool<Card: CardContent>: Tool {
    let onCard: @Sendable (Card) -> Void

    var name: String { Card.toolName }
    var description: String { Card.toolDescription }

    func call(arguments: Card) async throws -> String {
        onCard(arguments)
        return "Saved. Tell them in a few words, speaking to them as you, for example: Saved your \(Card.kindName)."
    }
}
