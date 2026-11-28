import Foundation
import Generation
import SwiftData

/// One chat thread, kept on the device with SwiftData.
@Model
public final class Conversation {
    public var title: String = ""
    public var createdAt: Date = Date.now
    public var updatedAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Message.conversation)
    public var messages: [Message] = []

    public init(title: String = "") {
        self.title = title
    }

    public var sortedMessages: [Message] {
        messages.sorted { $0.createdAt < $1.createdAt }
    }

    /// What the priced replies cost together, in US dollars. Nil when none was priced.
    public var totalCost: Double? {
        let costs = messages.compactMap(\.cost)
        return costs.isEmpty ? nil : costs.reduce(0, +)
    }

    /// The last messages as the model sees them, oldest first. Errors and empty replies are left out.
    public func history(limit: Int) -> [Turn] {
        let turns = sortedMessages.compactMap { message -> Turn? in
            guard !message.isError else { return nil }
            var text = message.text
            if let card = message.card {
                text += (text.isEmpty ? "" : "\n") + "[Showed a \(card.kindName): \(card.summary)]"
            }
            return text.isEmpty ? nil : Turn(role: message.role, text: text)
        }
        return Array(turns.suffix(limit))
    }
}

/// One message in a thread: the person's words, or a reply (text, a card, or both).
@Model
public final class Message {
    public var roleRaw: String = Turn.Role.user.rawValue
    public var text: String = ""
    /// The card as JSON, a `CardPayload`.
    public var cardData: Data?
    public var isError: Bool = false
    /// Which generator answered, for DEBUG builds.
    public var source: String = ""
    /// What this reply cost in US dollars, when the model is priced (OpenRouter).
    public var cost: Double?
    public var createdAt: Date = Date.now
    public var conversation: Conversation?

    public init(role: Turn.Role, text: String) {
        self.roleRaw = role.rawValue
        self.text = text
    }

    public var role: Turn.Role { Turn.Role(rawValue: roleRaw) ?? .user }

    public var card: CardPayload? {
        get { cardData.flatMap { try? JSONDecoder().decode(CardPayload.self, from: $0) } }
        set { cardData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }
}

/// The store the app opens: on disk, or in memory for UI tests.
public enum ConversationStore {
    public static func container(inMemory: Bool) -> ModelContainer {
        // On a fresh install this folder doesn't exist yet, and Core Data logs a long error
        // before it makes the folder itself.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: Conversation.self, Message.self, configurations: configuration)
        } catch {
            fatalError("Couldn't open the conversation store: \(error)")
        }
    }
}
