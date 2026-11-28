import SwiftUI

/// One message: the person's in a bubble on the right; a reply as plain text on the left, with
/// its card below. A reply still waiting for its first word shows three breathing dots.
struct MessageRow: View {
    let message: Message

    var body: some View {
        switch message.role {
        case .user:
            Text(message.text)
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
                } else if message.text.isEmpty && message.card == nil {
                    TypingDots()
                } else if !message.text.isEmpty {
                    Text(Self.markdown(message.text))
                        .textSelection(.enabled)
                        .accessibilityIdentifier("reply")
                }
                if let card = message.card {
                    CardView(card: card)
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

/// Three dots that breathe while a reply is on its way.
struct TypingDots: View {
    @State private var on = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { index in
                Circle()
                    .frame(width: 7, height: 7)
                    .opacity(on ? 0.8 : 0.25)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(index) * 0.2), value: on)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
        .onAppear { on = true }
        .accessibilityLabel("Thinking")
        .accessibilityIdentifier("typing")
    }
}
