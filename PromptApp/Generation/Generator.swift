import Foundation

/// One earlier message, as the model sees it.
nonisolated struct Turn: Sendable, Equatable {
    enum Role: String, Sendable { case user, assistant }
    var role: Role
    var text: String
}

/// What a generator streams back while it answers.
nonisolated enum ReplyEvent: Sendable, Equatable {
    /// The reply's text so far (the whole text, not just the new part).
    case text(String)
    /// The model made a card.
    case card(Card)
}

/// Anything that can answer a conversation: Apple's on-device model, Claude, or the fake echo
/// used in DEBUG builds. Add your own (another provider, a local server) by conforming to this.
nonisolated protocol Generator: Sendable {
    /// Shown under a reply in DEBUG builds, so you can tell which one answered.
    var name: String { get }
    /// Whether it can answer right now (Apple Intelligence on, a key set, …).
    var isAvailable: Bool { get }
    /// Answers the conversation, whose last turn is the person's new message.
    func reply(to history: [Turn]) -> AsyncThrowingStream<ReplyEvent, any Error>
}

/// A failure to show in the thread, in words a person can act on.
nonisolated struct GeneratorError: LocalizedError, Equatable {
    var message: String
    var errorDescription: String? { message }
}

/// Picks who answers: Apple's on-device model when it's there, else Claude when it's set up,
/// else (DEBUG builds only) the fake echo, so the Simulator always gets a reply.
enum Generators {
    /// The app's instructions plus the date and time, which neither model knows on its own.
    nonisolated static func instructions(now: Date = .now, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(date: .complete, time: .shortened)
        style.timeZone = timeZone
        return AppConfig.instructions + "\n\nIt is now \(now.formatted(style)), time zone \(timeZone.identifier)."
    }

    static func current(arguments: [String] = ProcessInfo.processInfo.arguments) -> Result<any Generator, GeneratorError> {
        #if DEBUG
            if arguments.contains("-echo") { return .success(EchoGenerator()) }
        #endif
        let onDevice = OnDeviceGenerator()
        if onDevice.isAvailable { return .success(onDevice) }
        let claude = ClaudeGenerator(config: .fromBundle())
        if claude.isAvailable { return .success(claude) }
        #if DEBUG
            return .success(EchoGenerator())
        #else
            return .failure(GeneratorError(message: onDevice.unavailableReason))
        #endif
    }
}
