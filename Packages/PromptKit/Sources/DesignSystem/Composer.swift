import SwiftUI

/// The glass composer at the bottom of the chat, one capsule: + (a new conversation), the box
/// (grows to five lines), the mic (tap to listen, tap again to stop) and send. Return sends. While a
/// reply streams in, send turns into stop.
public struct Composer: View {
    @Binding var text: String
    /// Shown in the empty box, and its accessibility label.
    let placeholder: String
    let isListening: Bool
    /// A reply is streaming in; send waits for it.
    let isCreating: Bool
    let onSend: () -> Void
    let onMic: () -> Void
    let onNew: () -> Void
    let onStop: () -> Void

    public init(
        text: Binding<String>, placeholder: String, isListening: Bool, isCreating: Bool,
        onSend: @escaping () -> Void, onMic: @escaping () -> Void, onNew: @escaping () -> Void,
        onStop: @escaping () -> Void = {}
    ) {
        _text = text
        self.placeholder = placeholder
        self.isListening = isListening
        self.isCreating = isCreating
        self.onSend = onSend
        self.onMic = onMic
        self.onNew = onNew
        self.onStop = onStop
    }

    /// The typed box's height, to show the clear button once the text runs past one line.
    @State private var fieldHeight: CGFloat = 0

    private static let button: CGFloat = 34
    private static let inset: CGFloat = 7

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isListening && !isCreating
    }

    /// More than one line typed (one line is about 34 pt tall with its padding).
    private var showsClear: Bool { !isListening && !text.isEmpty && fieldHeight > 46 }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            circle("plus", size: 18, weight: .regular, fill: 0.10, action: onNew)
                .disabled(isListening)
                .accessibilityLabel("New Chat")
                .accessibilityIdentifier("new-chat")

            Group {
                if isListening {
                    // Every word heard stays visible: the box scrolls, pinned to the newest words.
                    ScrollView {
                        Group {
                            if text.isEmpty {
                                Text("Listening…").foregroundStyle(.secondary)
                            } else {
                                HeardText(text: text)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                    }
                    .defaultScrollAnchor(.bottom, for: .sizeChanges)
                    .scrollIndicators(.hidden)
                    .frame(maxHeight: 120)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("composer")
                } else {
                    TextField(placeholder, text: $text, axis: .vertical)
                        .lineLimit(1...5)
                        .submitLabel(.send)
                        .padding(.vertical, 6)
                        .onChange(of: text) { _, value in
                            // Return in a growing field adds a line; here it sends, as the Send key says.
                            guard value.hasSuffix("\n") else { return }
                            text = String(value.dropLast())
                            onSend()
                        }
                        .accessibilityLabel(placeholder)
                        .accessibilityIdentifier("composer")
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            fieldHeight = $0
                        }
                }
            }
            .font(.system(size: 18))
            .frame(minHeight: Self.button)

            circle(isListening ? "waveform" : "mic.fill", size: 16, weight: .medium, fill: 0.10, action: onMic)
                .symbolEffect(.variableColor.iterative, isActive: isListening)
                .disabled(isCreating)
                .accessibilityLabel(isListening ? "Stop Listening" : "Speak")
                .accessibilityIdentifier("mic")

            // While listening, send fades out and the mic slides into its place; it slides back on stop.
            if isCreating {
                circle("stop.fill", size: 13, weight: .semibold, fill: 0.32, action: onStop)
                    .accessibilityLabel("Stop")
                    .accessibilityIdentifier("stop")
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
            } else if !isListening {
                circle("arrow.up", size: 16, weight: .semibold, fill: 0.32, action: onSend)
                    .disabled(!canSend)
                    .accessibilityLabel("Send")
                    .accessibilityIdentifier("send")
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .padding(Self.inset)
        // Long text gets an X in the top corner, above send, that clears the box; the capsule grows
        // just enough on two lines that the X never covers send.
        .frame(minHeight: showsClear ? Self.inset * 2 + Self.button + 26 + 8 : 0, alignment: .bottom)
        .overlay(alignment: .topTrailing) {
            if showsClear {
                Button {
                    text = ""
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(.primary.opacity(0.10)))
                        .contentShape(Circle().inset(by: -8))
                }
                .buttonStyle(Pressable())
                .padding(.top, Self.inset)
                .padding(.trailing, Self.inset + (Self.button - 26) / 2)
                .accessibilityLabel("Clear")
                .accessibilityIdentifier("clear")
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        // A capsule on one line (radius = half its height), a rounded box as it grows.
        .glassEffect(.regular, in: .rect(cornerRadius: (Self.button + Self.inset * 2) / 2))
        .padding(.horizontal, 18)
        .padding(.bottom, 8)
        .animation(.smooth(duration: 0.35), value: isListening)
        .animation(.smooth(duration: 0.25), value: isCreating)
        .animation(.smooth(duration: 0.25), value: showsClear)
    }

    /// A round button inside the capsule: a soft fill of the label colour, no blue.
    private func circle(
        _ symbol: String, size: CGFloat, weight: Font.Weight, fill: Double,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: weight))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: Self.button, height: Self.button)
                .background(Circle().fill(.primary.opacity(fill)))
                .contentShape(Circle())
        }
        .buttonStyle(Pressable())
    }
}

/// Dims and shrinks a touch while pressed; dims when disabled.
public struct Pressable: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.35)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

/// The words heard so far. Each new letter fades in over `fade`, a beat after the one before it, so
/// words sweep in left to right however the recogniser delivers them (often one word at a time).
/// What was already there when listening began shows at once.
private struct HeardText: View {
    let text: String
    /// When each character starts to appear.
    @State private var births: [Date] = []

    static let fade = 0.35
    static let stagger = 0.022

    var body: some View {
        TimelineView(.animation) { timeline in
            Text(text)
                .textRenderer(FadeInRenderer(births: births, now: timeline.date, fade: Self.fade))
        }
        .onAppear { births = Array(repeating: .distantPast, count: text.count) }
        .onChange(of: text) { _, new in
            let count = new.count
            if count <= births.count {
                // A revision ("ten" → "10") or a shorter guess: letters already there stay visible.
                births.removeLast(births.count - count)
                return
            }
            // New letters queue up behind any still fading in, one stagger apart.
            var next = max(Date.now, (births.last ?? .distantPast).addingTimeInterval(Self.stagger))
            for _ in births.count..<count {
                births.append(next)
                next = next.addingTimeInterval(Self.stagger)
            }
        }
    }
}

/// Draws each glyph with an opacity from how long ago its character was born: 0 → 1 over `fade`.
private struct FadeInRenderer: TextRenderer {
    let births: [Date]
    let now: Date
    let fade: Double

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    var ctx = context
                    if let birth = births.isEmpty ? nil : births[min(index, births.count - 1)] {
                        let progress = min(1, max(0, now.timeIntervalSince(birth) / fade))
                        ctx.opacity = progress * progress * (3 - 2 * progress)  // smoothstep
                    }
                    ctx.draw(glyph)
                    index += 1
                }
            }
        }
    }
}
