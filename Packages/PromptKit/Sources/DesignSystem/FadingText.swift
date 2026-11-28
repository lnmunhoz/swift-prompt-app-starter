import SwiftUI

/// Text whose new characters fade in as it grows, sweeping left to right, the way chat apps show
/// a streaming answer. Models send text in bursts (a token, then half a paragraph), so the reveal
/// doesn't follow the network: characters come in at a steady `pace`, each fading in over `fade`.
/// When a burst puts the reveal more than `maxLag` behind, it speeds up (to `fastestPace` at most)
/// to catch up, so a burst sweeps in rather than appearing at once. Text that's already there when
/// the view appears shows at once unless `fadesInFirstText` is set. Once every character is in, the
/// animation stops.
public struct FadingText: View {
    let content: AttributedString
    let fadesInFirstText: Bool
    let fade: Double
    let pace: Double
    let fastestPace: Double
    let maxLag: Double

    /// - Parameters:
    ///   - pace: Seconds between characters while the reveal keeps up (0.014 is about 70 a second).
    ///   - fastestPace: Seconds between characters when it's catching up.
    ///   - maxLag: How far behind the text that has arrived the reveal may fall before it speeds up.
    public init(
        _ content: AttributedString, fadesInFirstText: Bool = false, fade: Double = 0.35, pace: Double = 0.014,
        fastestPace: Double = 0.004, maxLag: Double = 1.2
    ) {
        self.content = content
        self.fadesInFirstText = fadesInFirstText
        self.fade = fade
        self.pace = pace
        self.fastestPace = fastestPace
        self.maxLag = maxLag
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
        let now = Date.now
        // New characters queue behind the ones still waiting to appear.
        let queueEnd = max(now, births.last ?? .distantPast)
        let room = maxLag - queueEnd.timeIntervalSince(now)
        let step = room > 0 ? min(pace, max(fastestPace, room / Double(added))) : fastestPace
        var next = births.isEmpty ? now : max(now, queueEnd.addingTimeInterval(step))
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
