import SwiftUI

/// Three dots that breathe while a reply is on its way.
public struct TypingDots: View {
    @State private var on = false

    public init() {}

    public var body: some View {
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
