import Foundation

/// A fake model for DEBUG builds and UI tests: says the prompt back a few words at a time, and
/// makes the card's example when the prompt mentions the card's kind. Lets the Simulator answer
/// without Apple Intelligence or a key.
public struct EchoGenerator<Card: CardContent>: Generator {
    public let name = "Echo (DEBUG)"
    public let isAvailable = true
    public var wordDelay: Duration
    /// What each reply pretends to cost, to show costs in UI tests.
    public var cost: Double?

    public init(wordDelay: Duration = .milliseconds(60), cost: Double? = nil) {
        self.wordDelay = wordDelay
        self.cost = cost
    }

    public func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        let prompt = history.last?.text ?? ""
        let delay = wordDelay
        let cost = cost
        return AsyncThrowingStream { continuation in
            let task = Task {
                var text = ""
                for word in "Echo: \(prompt)".split(separator: " ") {
                    try? await Task.sleep(for: delay)
                    if Task.isCancelled { break }
                    text += text.isEmpty ? String(word) : " \(word)"
                    continuation.yield(.text(text))
                }
                if prompt.localizedCaseInsensitiveContains(Card.kindName) {
                    continuation.yield(.card(CardPayload(Card.example)))
                }
                if let cost { continuation.yield(.cost(cost)) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
