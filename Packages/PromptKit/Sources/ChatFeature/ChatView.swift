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
                            isCreating: isReplying, onSend: send, onMic: mic, onNew: newConversation)
                    }
                }
                .sheet(isPresented: $showsList) {
                    ConversationList(selection: $conversation)
                }
                .sheet(isPresented: $showsSettings) {
                    SettingsView(generator: generator)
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
            ThreadView(conversation: conversation, card: card)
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
        let history = thread.history(limit: config.historyLimit)
        let reply = Message(role: .assistant, text: "")
        reply.createdAt = asked.createdAt.addingTimeInterval(0.001)
        thread.messages.append(reply)
        thread.updatedAt = .now
        conversation = thread
        isReplying = true

        Task {
            await stream(into: reply, history: history)
            isReplying = false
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
                    }
                }
                if reply.text.isEmpty, reply.card == nil {
                    reply.text = "No answer came back. Try again."
                    reply.isError = true
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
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

/// The messages of one conversation, newest at the bottom, following new text as it streams in.
struct ThreadView<CardBody: View>: View {
    let conversation: Conversation
    let card: (CardPayload) -> CardBody

    var body: some View {
        let messages = conversation.sortedMessages
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(messages) { message in
                    MessageRow(message: message, card: card)
                        .id(message.id)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollDismissesKeyboard(.interactively)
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
