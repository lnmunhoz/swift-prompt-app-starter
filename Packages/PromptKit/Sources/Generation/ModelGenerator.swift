import AnyLanguageModel
import Foundation

/// Any model AnyLanguageModel supports (Apple's on-device model, Claude, an OpenAI-compatible
/// server such as OpenRouter), answering through one session with the card tool. Earlier turns go
/// in as the session's transcript, so the model sees a real conversation.
public struct ModelGenerator<Card: CardContent>: Generator {
    public let name: String
    /// Names the model in error messages, such as "The on-device model" or "Claude".
    public let label: String
    public let model: any LanguageModel
    /// The app's instructions. The date and time are added on each reply.
    public let instructions: String
    public var options: GenerationOptions
    /// The model's price, looked up after each reply to work out its cost. Nil for free models.
    public var price: (@Sendable () async -> TokenPrice?)?
    /// What the provider said the reply cost, when it says (OpenRouter does, searches included).
    /// Used instead of working it out from `price`.
    public var reportedCost: ReportedCost?

    public init(
        name: String, label: String, model: any LanguageModel, instructions: String,
        options: GenerationOptions = GenerationOptions(), price: (@Sendable () async -> TokenPrice?)? = nil,
        reportedCost: ReportedCost? = nil
    ) {
        self.price = price
        self.reportedCost = reportedCost
        self.name = name
        self.label = label
        self.model = model
        self.instructions = instructions
        self.options = options
    }

    public var isAvailable: Bool { model.isAvailable }

    public func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        let model = model
        let options = options
        let label = label
        let price = price
        let reportedCost = reportedCost
        reportedCost?.reset()
        let instructions = Generators.instructions(instructions)
        return AsyncThrowingStream { continuation in
            let task = Task {
                guard let prompt = history.last?.text else { return continuation.finish() }
                // A model sometimes fails on the first request while it loads; one retry fixes
                // that. Only before any text has arrived, so the reply never repeats.
                for attempt in 1...2 {
                    var gotText = false
                    let tool = CardTool<Card> { card in continuation.yield(.card(CardPayload(card))) }
                    let session = LanguageModelSession(
                        model: model, tools: [tool],
                        transcript: Self.transcript(instructions: instructions, tool: tool, earlier: history.dropLast()))
                    do {
                        for try await snapshot in session.streamResponse(to: prompt, options: options) {
                            gotText = true
                            continuation.yield(.text(snapshot.content))
                        }
                        if let charged = reportedCost?.value {
                            continuation.yield(.cost(charged))
                        } else if let price, let cost = await Self.cost(of: session.usage, price: price) {
                            continuation.yield(.cost(cost))
                        }
                        return continuation.finish()
                    } catch is CancellationError {
                        return continuation.finish(throwing: CancellationError())
                    } catch {
                        let failure = Self.failure(for: error, label: label)
                        if attempt == 1, !gotText, failure.retry, !Task.isCancelled { continue }
                        return continuation.finish(throwing: GeneratorError(message: failure.message))
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// What the session's tokens cost, every request of the reply included. Nil when the provider
    /// reported no tokens or the price isn't known.
    static func cost(of usage: LanguageModelSession.Usage, price: () async -> TokenPrice?) async -> Double? {
        guard usage.totalTokenCount > 0, let price = await price() else { return nil }
        let tokens = TokenUsage(
            input: usage.input.totalTokenCount, cachedInput: usage.input.cachedTokenCount,
            output: usage.output.totalTokenCount)
        return tokens.cost(at: price)
    }

    /// The instructions, with the card tool, then the earlier turns.
    static func transcript(instructions: String, tool: CardTool<Card>, earlier: some Collection<Turn>) -> Transcript {
        let start = Transcript.Entry.instructions(
            Transcript.Instructions(
                segments: [.text(.init(content: instructions))],
                toolDefinitions: [Transcript.ToolDefinition(tool: tool)]))
        let turns = earlier.map { turn -> Transcript.Entry in
            let segments: [Transcript.Segment] = [.text(.init(content: turn.text))]
            switch turn.role {
            case .user: return .prompt(Transcript.Prompt(segments: segments))
            case .assistant: return .response(Transcript.Response(assetIDs: [], segments: segments))
            }
        }
        return Transcript(entries: [start] + turns)
    }

    /// What to do when the model fails: retry, and what to tell the person. Errors about the
    /// request itself won't change on a second try. Anything else is retried, including the
    /// errors Apple's model service sends without a type (`GenerationError error -1`), which come
    /// and go while the model loads or is busy.
    static func failure(for error: any Error, label: String) -> (retry: Bool, message: String) {
        if let failure = networkFailure(for: error, label: label) { return failure }
        let kind: GenerationFailure? =
            if let error = error as? LanguageModelSession.GenerationError {
                GenerationFailure(error)
            } else {
                GenerationFailure.fromFoundationModels(error)
            }
        switch kind {
        case .refused: return (false, "\(label) wouldn't answer that. Try asking another way.")
        case .tooLong: return (false, "This conversation is too long for \(label.lowercasedFirst). Start a new one.")
        case .language: return (false, "\(label) doesn't support this language yet.")
        case .busy: return (true, "\(label) is busy. Try again in a moment.")
        case nil: return (true, "\(label) couldn't answer. Try again.")
        }
    }

    /// A rejected key, a busy server or no connection. Nil when the error isn't one of these.
    private static func networkFailure(for error: any Error, label: String) -> (retry: Bool, message: String)? {
        if let error = error as? HTTPTransportError, let status = error.response?.status.code {
            switch status {
            case 401, 403: return (false, "\(label) didn't accept the API key. Check Config/Secrets.xcconfig.")
            case 429: return (true, "\(label) is busy. Try again in a moment.")
            default: return (true, "\(label) couldn't answer. Try again.")
            }
        }
        let offline: Set<URLError.Code> = [.notConnectedToInternet, .networkConnectionLost, .cannotFindHost]
        if let error = error as? URLError, offline.contains(error.code) {
            return (false, "\(label) needs the internet. Check the connection.")
        }
        return nil
    }
}

/// The failures worth their own message, from either framework's `GenerationError`. Apple's model
/// throws Foundation Models' own (see FoundationModelsErrors.swift); the others throw
/// AnyLanguageModel's.
enum GenerationFailure {
    case refused, tooLong, language, busy

    init?(_ error: LanguageModelSession.GenerationError) {
        switch error {
        case .guardrailViolation, .refusal: self = .refused
        case .exceededContextWindowSize: self = .tooLong
        case .unsupportedLanguageOrLocale: self = .language
        case .rateLimited, .concurrentRequests: self = .busy
        default: return nil
        }
    }
}

extension String {
    /// "The on-device model" becomes "the on-device model"; "Claude" stays as it is.
    fileprivate var lowercasedFirst: String {
        hasPrefix("The ") ? "the " + dropFirst(4) : self
    }
}
