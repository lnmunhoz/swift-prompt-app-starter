import Foundation

/// The words that make this app yours. Change these, `Card.swift` and `CardView.swift`, and the
/// shell (chat, mic, send, history) stays as it is.
nonisolated enum AppConfig {
    /// The title on the chat screen when no conversation is open.
    static let title = "Prompt App"

    /// The composer's placeholder and its accessibility label.
    static let placeholder = "Ask anything"

    /// The empty state, shown before the first message of a conversation.
    static let emptyTitle = "Ask for Anything"
    static let emptyMessage = "Type or say it below. Ask a question, or ask for a note."
    static let emptyIcon = "sparkles"

    /// Tapping one puts it in the box. The first one is also what the fake mic "hears" in UI tests.
    static let examples = [
        "Make a note about tomorrow's dentist appointment at 9",
        "What's a good way to learn Swift?",
        "Note three ideas for a weekend trip",
    ]

    /// The model's instructions, for Apple's on-device model and for Claude alike.
    static let instructions = """
        You are a helpful assistant inside an iPhone app. Answer in a few short sentences of plain \
        text. Only when the person asks you to write, save or make a note, call the \(Card.toolName) \
        tool with the note, then reply with one short sentence. Answer every other question in text, \
        without a note.
        """

    /// How many earlier messages go to the model with each new one.
    static let historyLimit = 12
}
