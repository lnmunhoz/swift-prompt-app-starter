import DesignSystem
import Generation
import Persistence
import SwiftUI

/// One message: the person's in a bubble on the right; a reply as plain text on the left, with
/// its card below. A reply still waiting for its first word shows three breathing dots. Text can be
/// selected and copied. The last reply, when it failed, has a Try again button.
struct MessageRow<CardBody: View>: View {
    let message: Message
    let card: (CardPayload) -> CardBody
    var onRetry: (() -> Void)?
    /// This reply is streaming in now: its first words fade in too.
    var isLive = false

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 20).fill(.primary.opacity(0.08)))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
                .accessibilityIdentifier("user-message")
        case .assistant:
            VStack(alignment: .leading, spacing: 12) {
                if message.isError {
                    Label(message.text, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("reply-error")
                    if let onRetry {
                        Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                            .font(.subheadline)
                            .buttonStyle(.glass)
                            .accessibilityIdentifier("retry")
                    }
                } else if message.text.isEmpty && message.card == nil {
                    TypingDots()
                } else if !message.text.isEmpty {
                    // Long press to copy. Text selection would draw the text itself and skip the fade.
                    FadingText(Self.markdown(message.text), fadesInFirstText: isLive)
                        .contextMenu {
                            Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
                        }
                        .accessibilityIdentifier("reply")
                }
                if let payload = message.card {
                    card(payload)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                if !footer.isEmpty {
                    Text(footer)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .accessibilityIdentifier("reply-footer")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.smooth(duration: 0.3), value: message.card)
        }
    }

    /// Under a reply: what it cost, and in DEBUG builds which model answered.
    private var footer: String {
        var parts: [String] = []
        #if DEBUG
            if !message.source.isEmpty { parts.append(message.source) }
        #endif
        if let cost = message.cost { parts.append(CostText.dollars(cost)) }
        return parts.joined(separator: " · ")
    }

    /// Bold, italics, code and links from the model's Markdown; anything else as typed.
    private static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
