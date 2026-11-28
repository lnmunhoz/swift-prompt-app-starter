import Foundation
import FoundationModels

/// Apple's on-device model (Foundation Models): free, private, works offline. Needs an iPhone
/// with Apple Intelligence turned on.
nonisolated struct OnDeviceGenerator: Generator {
    let name = "On-device"

    var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// Why it can't answer, in words for the person.
    var unavailableReason: String {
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

    func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let tool = MakeCardTool { card in continuation.yield(.card(card)) }
                let session = LanguageModelSession(tools: [tool], instructions: AppConfig.instructions)
                do {
                    for try await snapshot in session.streamResponse(to: Self.prompt(from: history)) {
                        continuation.yield(.text(snapshot.content))
                    }
                    continuation.finish()
                } catch let error as LanguageModelSession.GenerationError {
                    continuation.finish(throwing: GeneratorError(message: Self.message(for: error)))
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// The on-device session is fresh each time, so earlier turns go in the prompt as a transcript.
    static func prompt(from history: [Turn]) -> String {
        guard let last = history.last else { return "" }
        let earlier = history.dropLast()
        guard !earlier.isEmpty else { return last.text }
        let transcript =
            earlier
            .map { "\($0.role == .user ? "Person" : "You"): \($0.text)" }
            .joined(separator: "\n")
        return "The conversation so far:\n\(transcript)\n\nThe person now says: \(last.text)"
    }

    private static func message(for error: LanguageModelSession.GenerationError) -> String {
        switch error {
        case .guardrailViolation, .refusal:
            return "The on-device model wouldn't answer that. Try asking another way."
        case .exceededContextWindowSize:
            return "This conversation is too long for the on-device model. Start a new one."
        case .unsupportedLanguageOrLocale:
            return "The on-device model doesn't support this language yet."
        default:
            return error.localizedDescription
        }
    }
}

/// The tool Apple's model calls to make a card; the card goes straight to the thread.
nonisolated struct MakeCardTool: Tool {
    let name = Card.toolName
    let description = Card.toolDescription
    let onCard: @Sendable (Card) -> Void

    func call(arguments: Card) async throws -> String {
        onCard(arguments)
        return "The \(Card.kindName) is now on the person's screen. Reply with one short sentence."
    }
}
