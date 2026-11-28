import Foundation

/// A fake model for DEBUG builds and UI tests: says the prompt back a few words at a time, and
/// makes a card when the prompt mentions a note. Lets the Simulator answer without Apple
/// Intelligence or a Claude key.
nonisolated struct EchoGenerator: Generator {
    let name = "Echo (DEBUG)"
    let isAvailable = true
    var wordDelay: Duration = .milliseconds(60)

    func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error> {
        let prompt = history.last?.text ?? ""
        let delay = wordDelay
        return AsyncThrowingStream { continuation in
            let task = Task {
                let reply = "Echo: \(prompt)"
                var text = ""
                for word in reply.split(separator: " ") {
                    try? await Task.sleep(for: delay)
                    if Task.isCancelled { break }
                    text += text.isEmpty ? String(word) : " \(word)"
                    continuation.yield(.text(text))
                }
                if prompt.localizedCaseInsensitiveContains(Card.kindName) {
                    continuation.yield(.card(Card(title: "Echo \(Card.kindName)", body: prompt, tags: ["echo"])))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
