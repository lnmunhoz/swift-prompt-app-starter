import AnyLanguageModel
import Foundation

/// The cloud models' settings: Info.plist, filled from Config/Secrets.xcconfig, plus what the
/// person saved on the Settings screen (`current()`). Empty values mean that model isn't set up.
public struct ModelSettings: Sendable, Equatable {
    public var claudeKey = ""
    /// Your own proxy that holds the Claude key. The app then sends no key, and calls
    /// `<proxy>/v1/messages` instead of Anthropic.
    public var claudeProxy: URL?
    public var claudeModel = "claude-opus-5-5"
    public var openRouterKey = ""
    public var openRouterModel = "openrouter/auto"
    public var choice = ModelChoice.automatic
    /// OpenRouter models may search the web (OpenRouter's web search tool).
    public var webSearch = false

    public init() {}

    public var hasClaude: Bool { claudeProxy != nil || !claudeKey.isEmpty }
    public var hasOpenRouter: Bool { !openRouterKey.isEmpty }

    public static func fromBundle(_ bundle: Bundle = .main) -> ModelSettings {
        func value(_ key: String) -> String {
            (bundle.object(forInfoDictionaryKey: key) as? String ?? "").trimmingCharacters(in: .whitespaces)
        }
        var settings = ModelSettings()
        settings.claudeKey = value("ClaudeAPIKey")
        settings.claudeProxy = URL(string: value("ClaudeProxyURL")).flatMap { $0.host() == nil ? nil : $0 }
        if !value("ClaudeModel").isEmpty { settings.claudeModel = value("ClaudeModel") }
        settings.openRouterKey = value("OpenRouterAPIKey")
        if !value("OpenRouterModel").isEmpty { settings.openRouterModel = value("OpenRouterModel") }
        return settings
    }
}

/// Picks who answers, and builds each model.
public enum Generators {
    /// The app's instructions plus the date and time, which no model knows on its own.
    public static func instructions(_ base: String, now: Date = .now, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(date: .complete, time: .shortened)
        style.timeZone = timeZone
        return base + "\n\nIt is now \(now.formatted(style)), time zone \(timeZone.identifier)."
    }

    /// Tells a model which model it is. Models don't reliably know: asked, some name another
    /// company's model they learned from. Nil (OpenRouter's Auto, which picks per message) adds nothing.
    public static func instructions(_ base: String, model: String?) -> String {
        guard let model else { return base }
        return base + "\n\nYou are \(model). If asked which model you are, say that."
    }

    /// OpenRouter when the person picked it on the Settings screen. Otherwise Apple's on-device model
    /// when it's there, else Claude when it's set up, else OpenRouter, else (DEBUG builds only) the
    /// fake echo, so the Simulator always gets a reply.
    public static func current<Card: CardContent>(
        card: Card.Type, instructions: String, settings: ModelSettings = .current(),
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> Result<any Generator, GeneratorError> {
        #if DEBUG
            if arguments.contains("-no-model") { return .failure(GeneratorError(message: "No model in this test.")) }
            if arguments.contains("-echo") {
                return .success(
                    EchoGenerator<Card>(
                        cost: arguments.contains("-echo-cost") ? 0.0012 : nil,
                        burstAfter: arguments.contains("-echo-burst") ? 3 : nil))
            }
        #endif
        if settings.choice == .openRouter {
            guard settings.hasOpenRouter else {
                return .failure(GeneratorError(message: "Paste your OpenRouter API key in Settings first."))
            }
            return .success(openRouter(card, instructions: instructions, settings: settings))
        }
        let onDevice = Self.onDevice(card, instructions: instructions)
        if onDevice.isAvailable { return .success(onDevice) }
        if settings.hasClaude { return .success(claude(card, instructions: instructions, settings: settings)) }
        if settings.hasOpenRouter { return .success(openRouter(card, instructions: instructions, settings: settings)) }
        #if DEBUG
            return .success(EchoGenerator<Card>())
        #else
            return .failure(GeneratorError(message: onDeviceUnavailableReason))
        #endif
    }

    /// Apple's on-device model (Foundation Models): free, private, works offline. Needs Apple
    /// Intelligence on. The Simulator uses the Mac's model.
    public static func onDevice<Card: CardContent>(_ card: Card.Type, instructions: String) -> ModelGenerator<Card> {
        ModelGenerator(
            name: "On-device", label: "The on-device model", model: SystemLanguageModel.default,
            instructions: Self.instructions(instructions, model: "Apple's on-device model"))
    }

    /// Claude through the Messages API, with the key from Secrets.xcconfig (local builds only) or
    /// through your proxy.
    public static func claude<Card: CardContent>(
        _ card: Card.Type, instructions: String, settings: ModelSettings
    ) -> ModelGenerator<Card> {
        let key = settings.claudeProxy == nil ? settings.claudeKey : ""
        let model = AnthropicLanguageModel(
            baseURL: settings.claudeProxy ?? AnthropicLanguageModel.defaultBaseURL,
            apiKey: key, model: settings.claudeModel)
        var options = GenerationOptions(maximumResponseTokens: 4096)
        // Chat replies don't need deep thinking; low effort answers faster.
        options[custom: AnthropicLanguageModel.self] = .init(effort: .low)
        return ModelGenerator(
            name: "Claude", label: "Claude", model: model,
            instructions: Self.instructions(instructions, model: "Anthropic's \(settings.claudeModel)"),
            options: options)
    }

    /// Any model on OpenRouter, through its OpenAI-compatible API. `openrouter/auto` picks one.
    public static func openRouter<Card: CardContent>(
        _ card: Card.Type, instructions: String, settings: ModelSettings
    ) -> ModelGenerator<Card> {
        let modelID = settings.openRouterModel
        let cost = ReportedCost()
        let model = OpenAILanguageModel(
            baseURL: URL(string: "https://openrouter.ai/api/v1/")!, apiKey: settings.openRouterKey, model: modelID,
            transport: OpenRouterTransport(webSearch: settings.webSearch, cost: cost))
        var options = GenerationOptions(maximumResponseTokens: 4096)
        // Token counts come back at the end of the stream, to work out what the reply cost.
        options[custom: OpenAILanguageModel.self] = .init(extraBody: [
            "stream_options": .object(["include_usage": .bool(true)])
        ])
        return ModelGenerator(
            name: modelID, label: "OpenRouter", model: model,
            instructions: Self.instructions(
                instructions, model: modelID == OpenRouterCatalog.auto.id ? nil : "\(modelID), through OpenRouter"),
            options: options, price: { await OpenRouterCatalog.price(of: modelID) }, reportedCost: cost)
    }

    /// Why Apple's model can't answer, in words for the person.
    public static var onDeviceUnavailableReason: String {
        switch SystemLanguageModel.default.availability {
        case .available:
            return ""
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Turn on Apple Intelligence in Settings to get answers."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still getting ready. Try again in a few minutes."
        case .unavailable(.deviceNotEligible):
            return "This iPhone can't run Apple Intelligence, and no other model is set up."
        case .unavailable:
            return "The on-device model isn't available right now."
        }
    }
}
