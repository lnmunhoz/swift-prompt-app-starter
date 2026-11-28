/// The words on the chat screen. The app fills this in `AppConfig`.
nonisolated public struct ChatConfig: Sendable {
    /// The title when no conversation is open.
    public var title: String
    /// The composer's placeholder and its accessibility label.
    public var placeholder: String
    /// The empty state, shown before the first message of a conversation.
    public var emptyTitle: String
    public var emptyMessage: String
    public var emptyIcon: String
    /// Tapping one puts it in the box. The first one is also what the fake mic "hears" in UI tests.
    public var examples: [String]
    /// How many earlier messages go to the model with each new one.
    public var historyLimit: Int

    public init(
        title: String, placeholder: String, emptyTitle: String, emptyMessage: String, emptyIcon: String,
        examples: [String], historyLimit: Int = 12
    ) {
        self.title = title
        self.placeholder = placeholder
        self.emptyTitle = emptyTitle
        self.emptyMessage = emptyMessage
        self.emptyIcon = emptyIcon
        self.examples = examples
        self.historyLimit = historyLimit
    }
}
