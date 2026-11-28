import Foundation
import Generation
import Persistence
import Testing

@Generable(description: "A test note")
struct TestCard {
    var title: String
}

extension TestCard: CardContent {
    static let kindName = "note"
    static let toolName = "makeNote"
    static let toolDescription = "Makes a note."
    static let example = TestCard(title: "This")

    var summary: String { title }
}

@Suite("Conversation")
struct ConversationTests {
    @Test func historyLeavesOutErrorsAndKeepsCards() {
        let conversation = Conversation(title: "T")
        let asked = Message(role: .user, text: "Note this")
        let reply = Message(role: .assistant, text: "Done.")
        reply.card = CardPayload(TestCard.example)
        let failed = Message(role: .assistant, text: "Network down")
        failed.isError = true
        for (offset, message) in [asked, reply, failed].enumerated() {
            message.createdAt = Date(timeIntervalSince1970: Double(offset))
            conversation.messages.append(message)
        }
        let history = conversation.history(limit: 10)
        #expect(history.count == 2)
        #expect(history[1].text.contains("[Showed a note: This]"))
    }

    @Test func totalCostAddsUpThePricedReplies() {
        let conversation = Conversation(title: "T")
        #expect(conversation.totalCost == nil)
        for cost in [0.001, nil, 0.0025] {
            let reply = Message(role: .assistant, text: "Hi")
            reply.cost = cost
            conversation.messages.append(reply)
        }
        #expect(abs((conversation.totalCost ?? 0) - 0.0035) < 1e-12)
    }

    @Test func cardSurvivesTheRoundTrip() {
        let message = Message(role: .assistant, text: "")
        message.card = CardPayload(TestCard.example)
        #expect(message.card?.decode(as: TestCard.self) == TestCard.example)
    }
}
