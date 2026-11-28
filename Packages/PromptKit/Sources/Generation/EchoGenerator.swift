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
    /// After this many words, the rest comes at once, the way a cloud model's text often arrives.
    public var burstAfter: Int?

    public init(wordDelay: Duration = .milliseconds(60), cost: Double? = nil, burstAfter: Int? = nil) {
        self.wordDelay = wordDelay
        self.cost = cost
        self.burstAfter = burstAfter
    }

    public func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        let prompt = history.last?.text ?? ""
        let delay = wordDelay
        let cost = cost
        let burstAfter = burstAfter
        return AsyncThrowingStream { continuation in
            let task = Task {
                var text = ""
                for (index, word) in "Echo: \(prompt)".split(separator: " ").enumerated() {
                    let bursting = burstAfter.map { index >= $0 } ?? false
                    if !bursting || index == burstAfter { try? await Task.sleep(for: delay) }
                    if Task.isCancelled { break }
                    text += text.isEmpty ? String(word) : " \(word)"
                    if !bursting { continuation.yield(.text(text)) }
                }
                if burstAfter != nil, !Task.isCancelled { continuation.yield(.text(text)) }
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
