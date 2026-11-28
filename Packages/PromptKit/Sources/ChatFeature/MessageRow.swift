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
                    Text(Self.markdown(message.text))
                        .textSelection(.enabled)
                        .accessibilityIdentifier("reply")
                }
                if let payload = message.card {
                    card(payload)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                #if DEBUG
                    if !message.source.isEmpty {
                        Text(message.source).font(.caption2).foregroundStyle(.tertiary)
                    }
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.smooth(duration: 0.3), value: message.card)
        }
    }

    /// Bold, italics, code and links from the model's Markdown; anything else as typed.
    private static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
