import Foundation
import SwiftData

/// One chat thread, kept on the device with SwiftData.
@Model
final class Conversation {
    var title: String = ""
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Message.conversation)
    var messages: [Message] = []

    init(title: String = "") {
        self.title = title
    }

    var sortedMessages: [Message] {
        messages.sorted { $0.createdAt < $1.createdAt }
    }

    /// The last messages as the model sees them, oldest first. Errors and empty replies are left out.
    func history(limit: Int) -> [Turn] {
        let turns = sortedMessages.compactMap { message -> Turn? in
            guard !message.isError else { return nil }
            var text = message.text
            if let card = message.card {
                text += (text.isEmpty ? "" : "\n") + "[Showed a \(Card.kindName): \(card.title)]"
            }
            return text.isEmpty ? nil : Turn(role: message.role, text: text)
        }
        return Array(turns.suffix(limit))
    }
}

/// One message in a thread: the person's words, or a reply (text, a card, or both).
@Model
final class Message {
    var roleRaw: String = Turn.Role.user.rawValue
    var text: String = ""
    var cardData: Data?
    var isError: Bool = false
    /// Which generator answered, for DEBUG builds.
    var source: String = ""
    var createdAt: Date = Date.now
    var conversation: Conversation?

    init(role: Turn.Role, text: String) {
        self.roleRaw = role.rawValue
        self.text = text
    }

    var role: Turn.Role { Turn.Role(rawValue: roleRaw) ?? .user }

    var card: Card? {
        get { cardData.flatMap { try? JSONDecoder().decode(Card.self, from: $0) } }
        set { cardData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }
}
