import ChatFeature
import Foundation

/// The words that make this app yours. Change these, `Card.swift` and `CardView.swift`, and the
/// shell in Packages/PromptKit (chat, mic, send, history, models) stays as it is.
nonisolated enum AppConfig {
    static let chat = ChatConfig(
        // The title on the chat screen when no conversation is open.
        title: "Prompt App",
        placeholder: "Ask anything",
        emptyTitle: "Ask for Anything",
        emptyMessage: "Type or say it below. Ask a question, or ask for a note.",
        emptyIcon: "sparkles",
        // Tapping one puts it in the box. The first one is also what the fake mic "hears" in UI tests.
        examples: [
            "Make a note about tomorrow's dentist appointment at 9",
            "What's a good way to learn Swift?",
            "Note three ideas for a weekend trip",
        ],
        // How many earlier messages go to the model with each new one.
        historyLimit: 12
    )

    /// The model's instructions, the same for every model.
    static let instructions = """
        You are a helpful assistant inside an iPhone app. Answer in a few short sentences of plain \
        text. Only when the person asks you to write, save or make a note, call the \(Card.toolName) \
        tool with the note, then reply with one short sentence. Answer every other question in text, \
        without a note.
        """
}
