import Generation
import Testing

@testable import PromptApp

/// Tests for what this app adds to the template. The shared parts are tested in
/// Packages/PromptKit/Tests.
@Suite("This app's card")
struct CardTests {
    @Test func survivesThePayloadRoundTrip() {
        let payload = CardPayload(Card.example)
        #expect(payload.decode(as: Card.self) == Card.example)
        #expect(payload.summary == Card.example.title)
    }

    @Test func instructionsNameTheCardTool() {
        #expect(AppConfig.instructions.contains(Card.toolName))
    }
}
