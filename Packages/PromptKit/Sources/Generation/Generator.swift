// The app's Card uses @Generable and @Guide, so importing Generation brings them along.
@_exported import AnyLanguageModel
import Foundation

/// One earlier message, as the model sees it.
public struct Turn: Sendable, Equatable {
    public enum Role: String, Sendable { case user, assistant }
    public var role: Role
    public var text: String

    public init(role: Role, text: String) {
        self.role = role
        self.text = text
    }
}

/// What a generator streams back while it answers.
public enum ReplyEvent: Sendable, Equatable {
    /// The reply's text so far (the whole text, not just the new part).
    case text(String)
    /// The model made a card.
    case card(CardPayload)
    /// What the reply cost in US dollars, when the model is priced (OpenRouter). Comes last.
    case cost(Double)
}

/// Anything that can answer a conversation. `ModelGenerator` covers every model AnyLanguageModel
/// supports; `EchoGenerator` is the fake one for DEBUG builds. Conform to this only for something
/// AnyLanguageModel can't reach.
public protocol Generator: Sendable {
    /// Shown under a reply in DEBUG builds, so you can tell which one answered.
    var name: String { get }
    /// Whether it can answer right now (Apple Intelligence on, a key set, …).
    var isAvailable: Bool { get }
    /// Answers the conversation, whose last turn is the person's new message.
    func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error>
}

/// A failure to show in the thread, in words a person can act on.
public struct GeneratorError: LocalizedError, Equatable {
    public var message: String
    public var errorDescription: String? { message }

    public init(message: String) {
        self.message = message
    }
}
