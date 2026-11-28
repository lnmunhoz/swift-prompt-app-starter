import Foundation
import Testing

@testable import PromptApp

@Suite("Claude's stream")
struct ClaudeStreamTests {
    private func feed(_ events: [String]) throws -> [ReplyEvent] {
        var stream = ClaudeStream()
        return try events.flatMap { try stream.handle(dataLine: "data: \($0)") }
    }

    @Test func textGrowsAsDeltasArrive() throws {
        let events = try feed([
            #"{"type":"message_start","message":{"id":"msg_1"}}"#,
            #"{"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}"#,
            #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello"}}"#,
            #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":" there"}}"#,
            #"{"type":"content_block_stop","index":0}"#,
            #"{"type":"message_stop"}"#,
        ])
        #expect(events == [.text("Hello"), .text("Hello there")])
    }

    @Test func toolInputBecomesACard() throws {
        let events = try feed([
            #"{"type":"content_block_start","index":1,"content_block":{"type":"tool_use","id":"t1","name":"\#(Card.toolName)","input":{}}}"#,
            #"{"type":"content_block_delta","index":1,"delta":{"type":"input_json_delta","partial_json":"{\"title\":\"Dentist\","}}"#,
            #"{"type":"content_block_delta","index":1,"delta":{"type":"input_json_delta","partial_json":"\"body\":\"At 9\",\"tags\":[\"health\"]}"}}"#,
            #"{"type":"content_block_stop","index":1}"#,
        ])
        #expect(events == [.card(Card(title: "Dentist", body: "At 9", tags: ["health"]))])
    }

    @Test func brokenToolInputIsSkipped() throws {
        let events = try feed([
            #"{"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"t1","name":"\#(Card.toolName)","input":{}}}"#,
            #"{"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"{\"title\":"}}"#,
            #"{"type":"content_block_stop","index":0}"#,
        ])
        #expect(events.isEmpty)
    }

    @Test func refusalThrows() {
        var stream = ClaudeStream()
        #expect(throws: GeneratorError.self) {
            _ = try stream.handle(dataLine: #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"}}"#)
        }
    }

    @Test func errorEventThrowsItsMessage() {
        var stream = ClaudeStream()
        #expect(throws: GeneratorError(message: "Overloaded")) {
            _ = try stream.handle(dataLine: #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#)
        }
    }
}

@Suite("Claude's request")
struct ClaudeRequestTests {
    @Test func directCallsSendTheKeyAndTheTool() throws {
        let generator = ClaudeGenerator(config: ClaudeConfig(apiKey: "sk-test", proxyURL: nil, model: "claude-opus-5-5"))
        let request = generator.makeRequest(history: [Turn(role: .user, text: "Hi")])
        #expect(request.url == ClaudeGenerator.apiURL)
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-test")
        let body = try #require(JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect(body["stream"] as? Bool == true)
        let tool = try #require((body["tools"] as? [[String: Any]])?.first)
        #expect(tool["name"] as? String == Card.toolName)
    }

    @Test func proxyCallsSendNoKey() {
        let proxy = URL(string: "https://proxy.example.com/v1/messages")
        let generator = ClaudeGenerator(config: ClaudeConfig(apiKey: "sk-test", proxyURL: proxy, model: "m"))
        let request = generator.makeRequest(history: [Turn(role: .user, text: "Hi")])
        #expect(request.url == proxy)
        #expect(request.value(forHTTPHeaderField: "x-api-key") == nil)
    }

    @Test func notConfiguredWithoutKeyOrProxy() {
        #expect(!ClaudeGenerator(config: ClaudeConfig(apiKey: "", proxyURL: nil, model: "m")).isAvailable)
    }
}

@Suite("Generators")
struct GeneratorTests {
    @Test func echoStreamsThePromptBack() async throws {
        var last = ""
        for try await event in EchoGenerator(wordDelay: .zero).reply(to: [Turn(role: .user, text: "hello world")]) {
            if case .text(let text) = event { last = text }
        }
        #expect(last == "Echo: hello world")
    }

    @Test func echoMakesACardWhenAskedForOne() async throws {
        var cards: [Card] = []
        let prompt = "make a \(Card.kindName) please"
        for try await event in EchoGenerator(wordDelay: .zero).reply(to: [Turn(role: .user, text: prompt)]) {
            if case .card(let card) = event { cards.append(card) }
        }
        #expect(cards.count == 1)
    }

    @Test func echoArgumentPicksEcho() throws {
        let generator = try Generators.current(arguments: ["-echo"]).get()
        #expect(generator is EchoGenerator)
    }

    @Test func instructionsTellTheModelTheDateAndTime() throws {
        let bangkok = try #require(TimeZone(identifier: "Asia/Bangkok"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = bangkok
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 22, minute: 12)))
        let instructions = Generators.instructions(now: now, timeZone: bangkok)
        #expect(instructions.hasPrefix(AppConfig.instructions))
        #expect(instructions.contains("2026"))
        #expect(instructions.contains("10:12"))
        #expect(instructions.contains("Asia/Bangkok"))
    }

    @Test func untypedModelErrorsAreRetriedWithAReadableMessage() {
        let error = NSError(domain: "FoundationModels.LanguageModelSession.GenerationError", code: -1)
        let failure = OnDeviceGenerator.failure(for: error)
        #expect(failure.retry)
        #expect(failure.message == "The on-device model couldn't answer. Try again.")
    }

    @Test func onDevicePromptCarriesEarlierTurns() {
        let prompt = OnDeviceGenerator.prompt(from: [
            Turn(role: .user, text: "Hi"),
            Turn(role: .assistant, text: "Hello!"),
            Turn(role: .user, text: "And now?"),
        ])
        #expect(prompt.contains("Person: Hi"))
        #expect(prompt.contains("You: Hello!"))
        #expect(prompt.hasSuffix("The person now says: And now?"))
    }
}

@Suite("Conversation")
@MainActor
struct ConversationTests {
    @Test func historyLeavesOutErrorsAndKeepsCards() {
        let conversation = Conversation(title: "T")
        let asked = Message(role: .user, text: "Note this")
        let reply = Message(role: .assistant, text: "Done.")
        reply.card = Card(title: "This", body: "Body", tags: [])
        let failed = Message(role: .assistant, text: "Network down")
        failed.isError = true
        for (offset, message) in [asked, reply, failed].enumerated() {
            message.createdAt = Date(timeIntervalSince1970: Double(offset))
            conversation.messages.append(message)
        }
        let history = conversation.history(limit: 10)
        #expect(history.count == 2)
        #expect(history[1].text.contains("[Showed a \(Card.kindName): This]"))
    }

    @Test func cardSurvivesTheRoundTrip() {
        let message = Message(role: .assistant, text: "")
        let card = Card(title: "A", body: "B", tags: ["c"])
        message.card = card
        #expect(message.card == card)
    }
}

@Suite("Speech")
struct SpeechTests {
    @Test func revisionIsNotANewUtterance() {
        #expect(!SpeechInput.isNewUtterance("10 rounds", after: "ten rounds"))
    }

    @Test func shortFreshResultIsANewUtterance() {
        #expect(SpeechInput.isNewUtterance("and then", after: "make a note about the dentist"))
    }
}
