import DesignSystem
import Generation
import Mic
import Persistence
import SwiftData
import SwiftUI

/// The one screen: the open conversation, the composer at the bottom, the conversation list and
/// Settings in the toolbar. A new conversation is only saved once its first message is sent.
///
/// The app gives it the words (`config`), who answers (`generator`, asked again on each send, so
/// turning on Apple Intelligence takes effect at once) and how its card looks (`card`).
public struct ChatView<CardBody: View>: View {
    let config: ChatConfig
    let generator: () -> Result<any Generator, GeneratorError>
    let card: (CardPayload) -> CardBody

    @Environment(\.modelContext) private var context

    @State private var conversation: Conversation?
    @State private var prompt = ""
    @State private var isReplying = false
    @State private var showsList = false
    @State private var showsSettings = false
    @State private var showsModels = false
    /// The reply streaming in now, so stop can cancel it.
    @State private var replyTask: Task<Void, Never>?
    @State private var speech = SpeechInput()
    /// What the box held when the mic started; the words spoken go after it.
    @State private var beforeSpeech = ""

    public init(
        config: ChatConfig, generator: @escaping () -> Result<any Generator, GeneratorError>,
        @ViewBuilder card: @escaping (CardPayload) -> CardBody
    ) {
        self.config = config
        self.generator = generator
        self.card = card
    }

    public var body: some View {
        NavigationStack {
            content
                .navigationTitle(conversation?.title ?? config.title)
                .navigationSubtitle(conversation?.totalCost.map(CostText.total) ?? "")
                .toolbarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 6) {
                        if let error = speech.error {
                            Label(error, systemImage: "mic.slash")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }
                        Composer(
                            text: $prompt, placeholder: config.placeholder, isListening: speech.isListening,
                            isCreating: isReplying, onSend: send, onMic: mic, onNew: newConversation,
                            onStop: { replyTask?.cancel() })
                    }
                }
                .sheet(isPresented: $showsList) {
                    ConversationList(selection: $conversation)
                }
                .sheet(isPresented: $showsSettings) {
                    SettingsView(generator: generator)
                }
                .sheet(isPresented: $showsModels) {
                    ModelSheet()
                }
                .onChange(of: speech.transcript) { _, words in
                    guard speech.isListening || !words.isEmpty else { return }
                    prompt = [beforeSpeech.trimmingCharacters(in: .whitespaces), words]
                        .filter { !$0.isEmpty }.joined(separator: " ")
                }
                .onAppear { speech.fakePhrase = config.examples.first ?? "hello" }
        }
    }

    @ViewBuilder private var content: some View {
        if let conversation, !conversation.messages.isEmpty {
            ThreadView(
                conversation: conversation, isReplying: isReplying, card: card, onRetry: retry,
                onPickModel: { showsModels = true }
            )
            .id(conversation.id)
        } else {
            EmptyStateView(config: config) { prompt = $0 }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Conversations", systemImage: "list.bullet") { showsList = true }
                .accessibilityIdentifier("conversations")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { showsSettings = true }
                .accessibilityIdentifier("settings")
        }
    }

    // MARK: Composer actions

    private func send() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isReplying, !speech.isListening else { return }
        speech.error = nil
        prompt = ""

        let thread = conversation ?? newSavedConversation(titled: text)
        let asked = Message(role: .user, text: text)
        thread.messages.append(asked)
        conversation = thread
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        startReply(in: thread, after: asked)
    }

    /// The last reply failed: drop it and ask again.
    private func retry() {
        guard !isReplying, let thread = conversation, let failed = thread.sortedMessages.last, failed.isError,
            let asked = thread.sortedMessages.last(where: { $0.role == .user })
        else { return }
        thread.messages.removeAll { $0.id == failed.id }
        context.delete(failed)
        startReply(in: thread, after: asked)
    }

    /// Adds an empty reply after `asked` and streams the model's answer into it.
    private func startReply(in thread: Conversation, after asked: Message) {
        let history = thread.history(limit: config.historyLimit)
        let reply = Message(role: .assistant, text: "")
        reply.createdAt = max(asked.createdAt, .now).addingTimeInterval(0.001)
        thread.messages.append(reply)
        thread.updatedAt = .now
        isReplying = true
        // Saving swaps SwiftData's temporary IDs for permanent ones, and the thread knows its rows
        // by ID. Save now, before any text, so the reply's row isn't rebuilt mid-stream (a rebuilt
        // row shows its text at once and cuts the fade short).
        try? context.save()

        replyTask = Task {
            await stream(into: reply, history: history)
            // Stopped before any words: the empty reply goes.
            if Task.isCancelled, reply.text.isEmpty, reply.card == nil, !reply.isError {
                thread.messages.removeAll { $0.id == reply.id }
                context.delete(reply)
            }
            isReplying = false
            replyTask = nil
            try? context.save()
        }
    }

    private func stream(into reply: Message, history: [Turn]) async {
        switch generator() {
        case .failure(let error):
            reply.text = error.message
            reply.isError = true
        case .success(let generator):
            reply.source = generator.name
            do {
                for try await event in generator.reply(to: history) {
                    switch event {
                    case .text(let text): reply.text = text
                    case .card(let card): reply.card = card
                    case .cost(let cost): reply.cost = cost
                    }
                }
                if Task.isCancelled { return }
                if reply.text.isEmpty, reply.card == nil {
                    reply.text = "No answer came back. Try again."
                    reply.isError = true
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                // Stop keeps what came so far; it isn't an error.
                if Task.isCancelled || error is CancellationError { return }
                reply.text = error.localizedDescription
                reply.isError = true
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    private func newSavedConversation(titled text: String) -> Conversation {
        let title = text.count > 40 ? String(text.prefix(40)).trimmingCharacters(in: .whitespaces) + "…" : text
        let thread = Conversation(title: title)
        context.insert(thread)
        return thread
    }

    /// The composer's +: a blank conversation, saved once its first message is sent.
    private func newConversation() {
        guard !speech.isListening else { return }
        conversation = nil
        prompt = ""
    }

    private func mic() {
        if speech.isListening {
            speech.stop()
        } else {
            beforeSpeech = prompt
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            Task { await speech.start() }
        }
    }
}

/// The messages of one conversation, newest at the bottom. Sending jumps to the bottom; a streaming
/// reply is followed only while the bottom is on screen, so reading back up isn't interrupted. Away
/// from the bottom, a button jumps back down.
struct ThreadView<CardBody: View>: View {
    let conversation: Conversation
    let isReplying: Bool
    let card: (CardPayload) -> CardBody
    /// Asks again after the last reply failed.
    let onRetry: () -> Void
    let onPickModel: () -> Void

    @State private var isAtBottom = true

    var body: some View {
        let messages = conversation.sortedMessages
        let last = messages.last
        ScrollViewReader { proxy in
            ScrollView {
                // Not lazy: scrolling to a row a LazyVStack hasn't built yet can stop short (seen with
                // the keyboard up), and the jump button then does nothing.
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(messages) { message in
                        MessageRow(
                            message: message, card: card,
                            onRetry: message.id == last?.id && message.isError ? onRetry : nil,
                            isLive: message.id == last?.id && isReplying, onPickModel: onPickModel
                        )
                        .id(message.id)
                    }
                    // On screen means the bottom is in view. An invisible last row is steadier than
                    // working it out from offsets, which shift with the keyboard and the composer.
                    Color.clear
                        .frame(height: 1)
                        .id(Self.bottom)
                        .onScrollVisibilityChange(threshold: 0.01) { isAtBottom = $0 }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("thread")
            // A new message (mine, or the reply starting) always shows.
            .onChange(of: messages.count) { scrollToBottom(proxy, animated: true) }
            .onChange(of: last?.text) { if isAtBottom { scrollToBottom(proxy, animated: false) } }
            .onChange(of: last?.card) { if isAtBottom { scrollToBottom(proxy, animated: true) } }
            .overlay(alignment: .bottom) {
                if !isAtBottom {
                    Button("Scroll to the newest message", systemImage: "arrow.down") {
                        scrollToBottom(proxy, animated: true)
                    }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 38, height: 38)
                    .contentShape(.circle)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    .accessibilityIdentifier("scroll-to-bottom")
                }
            }
            .animation(.smooth(duration: 0.2), value: isAtBottom)
        }
    }

    private static var bottom: String { "bottom" }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(Self.bottom, anchor: .bottom) }
        } else {
            proxy.scrollTo(Self.bottom, anchor: .bottom)
        }
    }
}

/// Before the first message: what the app does, and example prompts to tap.
struct EmptyStateView: View {
    let config: ChatConfig
    let onExample: (String) -> Void

    var body: some View {
        VStack(spacing: 24) {
            ContentUnavailableView {
                Label(config.emptyTitle, systemImage: config.emptyIcon)
            } description: {
                Text(config.emptyMessage)
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                ForEach(config.examples, id: \.self) { example in
                    Button(example) { onExample(example) }
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .buttonStyle(.glass)
                        .accessibilityIdentifier("example")
                }
            }
            .padding(.horizontal, 24)
        }
        .frame(maxHeight: .infinity)
    }
}
