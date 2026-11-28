import SwiftUI

/// Text whose new characters fade in as it grows, sweeping left to right, the way chat apps show
/// a streaming answer. Each batch of new characters (a token, a word) fades in over `fade`, one
/// `stagger` apart, and the whole batch starts within `maxSweep`, so a fast model never queues text
/// behind the stream. Text that's already there when the view appears shows at once unless
/// `fadesInFirstText` is set. Once every character is in, the animation stops.
public struct FadingText: View {
    let content: AttributedString
    let fadesInFirstText: Bool
    let fade: Double
    let stagger: Double
    let maxSweep: Double

    public init(
        _ content: AttributedString, fadesInFirstText: Bool = false, fade: Double = 0.4, stagger: Double = 0.012,
        maxSweep: Double = 0.3
    ) {
        self.content = content
        self.fadesInFirstText = fadesInFirstText
        self.fade = fade
        self.stagger = stagger
        self.maxSweep = maxSweep
    }

    /// When each character starts to appear.
    @State private var births: [Date] = []
    /// Every character is fully in: the timeline pauses.
    @State private var settled = true

    private var count: Int { content.characters.count }

    public var body: some View {
        TimelineView(.animation(paused: settled)) { timeline in
            Text(content)
                .textRenderer(FadeInRenderer(births: births, now: settled ? .distantFuture : timeline.date, fade: fade))
        }
        .onAppear {
            if fadesInFirstText {
                grow(to: count)
            } else {
                births = Array(repeating: .distantPast, count: count)
            }
        }
        .onChange(of: count) { _, new in grow(to: new) }
        .task(id: births.last) {
            guard let last = births.last else { return }
            let wait = last.addingTimeInterval(fade).timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if !Task.isCancelled { settled = true }
        }
    }

    private func grow(to count: Int) {
        if count <= births.count {
            // A revision or a shorter guess: characters already there stay visible.
            births.removeLast(births.count - count)
            return
        }
        let added = count - births.count
        let step = min(stagger, maxSweep / Double(added))
        let now = Date.now
        // New characters queue behind any still fading in, but never more than `maxSweep` behind.
        var next = max(now, min((births.last ?? .distantPast).addingTimeInterval(step), now.addingTimeInterval(maxSweep)))
        for _ in 0..<added {
            births.append(next)
            next = next.addingTimeInterval(step)
        }
        settled = false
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
