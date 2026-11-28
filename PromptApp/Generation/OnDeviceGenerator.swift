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
                let prompt = Self.prompt(from: history)
                // The model sometimes fails on the first request while it loads; one retry fixes
                // that. Only before any text has arrived, so the reply never repeats.
                for attempt in 1...2 {
                    var gotText = false
                    let tool = MakeCardTool { card in continuation.yield(.card(card)) }
                    let session = LanguageModelSession(tools: [tool], instructions: Generators.instructions())
                    do {
                        for try await snapshot in session.streamResponse(to: prompt) {
                            gotText = true
                            continuation.yield(.text(snapshot.content))
                        }
                        continuation.finish()
                        return
                    } catch is CancellationError {
                        continuation.finish(throwing: CancellationError())
                        return
                    } catch {
                        let failure = Self.failure(for: error)
                        if attempt == 1, !gotText, failure.retry, !Task.isCancelled { continue }
                        continuation.finish(throwing: GeneratorError(message: failure.message))
                        return
                    }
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

    /// What to do when the model fails: retry, and what to tell the person. Errors about the
    /// request itself won't change on a second try. Anything else is retried, including the
    /// errors the model service sends without a type (`GenerationError error -1`), which come
    /// and go while the model loads or is busy.
    static func failure(for error: any Error) -> (retry: Bool, message: String) {
        guard let error = error as? LanguageModelSession.GenerationError else {
            return (true, "The on-device model couldn't answer. Try again.")
        }
        switch error {
        case .guardrailViolation, .refusal:
            return (false, "The on-device model wouldn't answer that. Try asking another way.")
        case .exceededContextWindowSize:
            return (false, "This conversation is too long for the on-device model. Start a new one.")
        case .unsupportedLanguageOrLocale:
            return (false, "The on-device model doesn't support this language yet.")
        case .rateLimited:
            return (true, "The on-device model is busy. Try again in a moment.")
        default:
            return (true, "The on-device model couldn't answer. Try again.")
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
        return "Saved. Tell them in a few words, speaking to them as you, for example: Saved your \(Card.kindName)."
    }
}
