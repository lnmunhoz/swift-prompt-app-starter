import Foundation
import Testing

@testable import Generation

/// A card like an app's, for the tests.
@Generable(description: "A test note")
struct TestCard {
    var title: String
    var body: String
}

extension TestCard: CardContent {
    static let kindName = "note"
    static let toolName = "makeNote"
    static let toolDescription = "Makes a note."
    static let example = TestCard(title: "Dentist", body: "At 9")

    var summary: String { title }
}

@Suite("Echo")
struct EchoTests {
    @Test func streamsThePromptBack() async throws {
        var last = ""
        for try await event in EchoGenerator<TestCard>(wordDelay: .zero).reply(to: [Turn(role: .user, text: "hello world")]) {
            if case .text(let text) = event { last = text }
        }
        #expect(last == "Echo: hello world")
    }

    @Test func makesTheExampleCardWhenAskedForOne() async throws {
        var cards: [CardPayload] = []
        let prompt = "make a \(TestCard.kindName) please"
        for try await event in EchoGenerator<TestCard>(wordDelay: .zero).reply(to: [Turn(role: .user, text: prompt)]) {
            if case .card(let card) = event { cards.append(card) }
        }
        #expect(cards.map { $0.decode(as: TestCard.self) } == [TestCard.example])
    }
}

@Suite("Picking a model")
struct PickingTests {
    @Test func echoArgumentPicksEcho() throws {
        let generator = try Generators.current(card: TestCard.self, instructions: "", arguments: ["-echo"]).get()
        #expect(generator is EchoGenerator<TestCard>)
    }

    @Test func settingsComeFromInfoPlistKeys() {
        var settings = ModelSettings()
        #expect(!settings.hasClaude && !settings.hasOpenRouter)
        settings.claudeProxy = URL(string: "https://proxy.example.com")
        #expect(settings.hasClaude)
    }

    @Test func claudeThroughAProxyUsesTheProxy() throws {
        var settings = ModelSettings()
        settings.claudeKey = "sk-test"
        settings.claudeProxy = URL(string: "https://proxy.example.com")
        let generator = Generators.claude(TestCard.self, instructions: "", settings: settings)
        let model = try #require(generator.model as? AnthropicLanguageModel)
        #expect(model.baseURL.host() == "proxy.example.com")
    }
}

@Suite("Instructions and history")
struct TranscriptTests {
    @Test func instructionsTellTheModelWhichModelItIs() {
        #expect(
            Generators.instructions("Be brief.", model: "deepseek/deepseek-flash-latest").contains(
                "You are deepseek/deepseek-flash-latest."))
        #expect(Generators.instructions("Be brief.", model: nil) == "Be brief.")
    }

    @Test func instructionsTellTheModelTheDateAndTime() throws {
        let bangkok = try #require(TimeZone(identifier: "Asia/Bangkok"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = bangkok
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 22, minute: 12)))
        let instructions = Generators.instructions("Be brief.", now: now, timeZone: bangkok)
        #expect(instructions.hasPrefix("Be brief."))
        #expect(instructions.contains("2026"))
        #expect(instructions.contains("10:12"))
        #expect(instructions.contains("Asia/Bangkok"))
    }

    @Test func earlierTurnsBecomeTheTranscript() {
        let tool = CardTool<TestCard> { _ in }
        let transcript = ModelGenerator<TestCard>.transcript(
            instructions: "Be brief.", tool: tool,
            earlier: [Turn(role: .user, text: "Hi"), Turn(role: .assistant, text: "Hello!")])
        let entries = Array(transcript)
        #expect(entries.count == 3)
        guard case .instructions(let instructions) = entries.first else {
            Issue.record("The transcript should start with the instructions")
            return
        }
        #expect(instructions.toolDefinitions.map(\.name) == [TestCard.toolName])
        guard case .prompt = entries[1], case .response = entries[2] else {
            Issue.record("Earlier turns should be a prompt, then a response")
            return
        }
    }
}

@Suite("Failures")
struct FailureTests {
    @Test func untypedModelErrorsAreRetriedWithAReadableMessage() {
        let error = NSError(domain: "FoundationModels.LanguageModelSession.GenerationError", code: -1)
        let failure = ModelGenerator<TestCard>.failure(for: error, label: "The on-device model")
        #expect(failure.retry)
        #expect(failure.message == "The on-device model couldn't answer. Try again.")
    }

    @Test func offlineIsNotRetried() {
        let failure = ModelGenerator<TestCard>.failure(for: URLError(.notConnectedToInternet), label: "Claude")
        #expect(!failure.retry)
        #expect(failure.message == "Claude needs the internet. Check the connection.")
    }
}

@Suite("Settings screen")
struct SavedSettingsTests {
    @Test func savedValuesGoOnTopOfTheBuiltInOnes() {
        var built = ModelSettings()
        built.openRouterKey = "sk-built-in"
        let saved = built.overlaid(openRouterKey: " sk-pasted\n", openRouterModel: "openai/gpt-5", choice: .openRouter)
        #expect(saved.openRouterKey == "sk-pasted")
        #expect(saved.openRouterModel == "openai/gpt-5")
        #expect(saved.choice == .openRouter)
    }

    @Test func emptySavedValuesKeepTheBuiltInOnes() {
        var built = ModelSettings()
        built.openRouterKey = "sk-built-in"
        let saved = built.overlaid(openRouterKey: "", openRouterModel: nil, choice: nil)
        #expect(saved == built)
    }

    @Test func pickingOpenRouterSkipsTheOnDeviceModel() throws {
        var settings = ModelSettings()
        settings.choice = .openRouter
        settings.openRouterKey = "sk-test"
        settings.openRouterModel = "openai/gpt-5"
        let generator = try Generators.current(card: TestCard.self, instructions: "", settings: settings, arguments: [])
            .get()
        #expect(generator.name == "openai/gpt-5", "replies keep the model id, for the model chip")
    }

    @Test func pickingOpenRouterWithoutAKeyAsksForOne() {
        var settings = ModelSettings()
        settings.choice = .openRouter
        let result = Generators.current(card: TestCard.self, instructions: "", settings: settings, arguments: [])
        #expect(result.failure?.message == "Paste your OpenRouter API key in Settings first.")
    }

    @Test func catalogMarksFreeModelsAndSortsByName() throws {
        let json = """
            {"data": [
              {"id": "z/paid", "name": "Zeta", "pricing": {"prompt": "0.000003", "completion": "0.000015"}},
              {"id": "a/free:free", "name": "Alpha (free)", "pricing": {"prompt": "0", "completion": "0"}},
              {"id": "m/no-name"},
              {"id": "openrouter/auto", "name": "Auto", "pricing": {"prompt": "-1", "completion": "-1"}}
            ]}
            """
        let models = try OpenRouterCatalog.decode(Data(json.utf8))
        #expect(models.map(\.id) == ["a/free:free", "openrouter/auto", "m/no-name", "z/paid"])
        #expect(models.map(\.isFree) == [true, false, false, false])
        #expect(models[3].price == TokenPrice(input: 0.000003, output: 0.000015))
        #expect(models[1].price == nil, "auto's price depends on the model it picks")
    }

    @Test(arguments: [
        "gemini 3.8", "Gemini 3.8", "gemini3.8", "gemini-3.8", "GEMINI 3,8", "  gemini   3.8 ", "3.8 gemini",
        "google/gemini-3.8", "flash 3.8", "",
    ])
    func searchFindsAModelHoweverItsTyped(query: String) {
        let model = OpenRouterModel(id: "google/gemini-3.8-flash", name: "Google: Gemini 3.8 Flash", price: nil)
        #expect(model.matches(query))
    }

    @Test(arguments: ["gemini 3.7", "gemini 38", "claude", "gemini 3.8 pro"])
    func searchLeavesOutOtherModels(query: String) {
        let model = OpenRouterModel(id: "google/gemini-3.8-flash", name: "Google: Gemini 3.8 Flash", price: nil)
        #expect(!model.matches(query))
    }

    @Test func modelChipShowsTheShortName() {
        let free = OpenRouterModel(id: "nvidia/nemotron-3.5-super:free", name: "NVIDIA: Nemotron 3.5 Super (free)", price: nil)
        #expect(free.maker == "NVIDIA")
        #expect(free.shortName == "Nemotron 3.5 Super")
        #expect(OpenRouterModel(id: "x/y", name: "Plain", price: nil).maker == nil)
        #expect(OpenRouterCatalog.shortName(ofID: "nvidia/nemotron-3.5-super:free") == "nemotron-3.5-super")
        #expect(OpenRouterCatalog.shortName(ofID: "Echo (DEBUG)") == "Echo (DEBUG)")
    }

    @Test func replyCostCountsCachedInputAtItsOwnPrice() {
        let price = TokenPrice(input: 0.000003, output: 0.000015, cachedInput: 0.0000003)
        let usage = TokenUsage(input: 1_000, cachedInput: 400, output: 200)
        // 600 × $3/M + 400 × $0.30/M + 200 × $15/M
        #expect(abs(usage.cost(at: price) - 0.00492) < 1e-12)
        #expect(TokenUsage(input: 10, output: 10).cost(at: TokenPrice(input: 0, output: 0)) == 0)
    }
}

extension Result {
    fileprivate var failure: Failure? {
        if case .failure(let error) = self { error } else { nil }
    }
}
