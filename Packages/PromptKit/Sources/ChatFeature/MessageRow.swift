import DesignSystem
import Generation
import Persistence
import SwiftUI

/// One message: the person's in a bubble on the right; a reply as plain text on the left, with
/// its card below. A reply still waiting for its first word shows three breathing dots. Text can be
/// selected and copied. The last reply, when it failed, has a Try again button. Under a reply, a chip
/// names the model that answered and opens the model picker, next to what the reply cost.
struct MessageRow<CardBody: View>: View {
    let message: Message
    let card: (CardPayload) -> CardBody
    var onRetry: (() -> Void)?
    /// This reply is streaming in now: its first words fade in too.
    var isLive = false
    /// Opens the model picker, from the chip under a reply.
    var onPickModel: (() -> Void)?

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
                if !message.source.isEmpty || message.cost != nil, !message.text.isEmpty || message.card != nil {
                    ReplyFooter(message: message, onPickModel: onPickModel)
                }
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

/// Under a reply: a chip with the model that answered, which opens the model picker, and the cost.
private struct ReplyFooter: View {
    let message: Message
    let onPickModel: (() -> Void)?

    /// The catalog's name for an OpenRouter model, once the catalog has loaded.
    @State private var model: OpenRouterModel?

    private var name: String { model?.shortName ?? OpenRouterCatalog.shortName(ofID: message.source) }

    var body: some View {
        HStack(spacing: 8) {
            if !message.source.isEmpty {
                Button {
                    onPickModel?()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkle").font(.system(size: 10, weight: .semibold))
                        Text(name).lineLimit(1)
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.primary.opacity(0.06), in: .capsule)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .disabled(onPickModel == nil)
                .accessibilityLabel("Model: \(name)")
                .accessibilityHint("Picks who answers next")
                .accessibilityIdentifier("model-chip")
            }
            if let cost = message.cost {
                Text(CostText.dollars(cost))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .accessibilityIdentifier("reply-cost")
            }
        }
        // OpenRouter model ids have a slash; other answerers already have a readable name.
        .task(id: message.source) {
            if message.source.contains("/") { model = await OpenRouterCatalog.model(message.source) }
        }
    }
}
