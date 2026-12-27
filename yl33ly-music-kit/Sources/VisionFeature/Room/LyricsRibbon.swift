#if os(visionOS)
import NavidromeKit
import SwiftUI
import Tokens
import yl33lyMusicCore

struct LyricsRibbon: View {
    let session: AppModel.Session

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.interval)) { context in
            if let lyrics = session.lyrics.lyrics, lyrics.isSynced {
                let current = lyrics.currentLineIndex(at: session.playback.position(at: context.date)) ?? 0
                ZStack {
                    ForEach(lyrics.lines.filter { abs($0.id - current) <= Self.reach }) { line in
                        row(line, distance: line.id - current)
                    }
                }
                .animation(reduceMotion ? nil : Motion.standard, value: current)
            }
        }
        .frame(width: Self.width, height: Self.height)
        .allowsHitTesting(false)
        .task(id: session.playback.track?.id) { await session.lyrics.load() }
    }

    private func row(_ line: Lyrics.Line, distance: Int) -> some View {
        Text(verbatim: line.text)
            .font(.system(size: Self.fontSize, weight: .bold, design: .rounded))
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .opacity(distance == 0 ? 1 : Self.dimmed / Double(abs(distance)))
            .offset(y: CGFloat(distance) * Self.spacing)
            .offset(z: -CGFloat(abs(distance)) * Self.recession)
            .transition(.opacity)
            .accessibilityHidden(distance != 0)
    }

    private static let interval: TimeInterval = 0.2
    private static let reach = 2
    private static let dimmed = 0.45
    private static let fontSize: CGFloat = 44
    private static let spacing: CGFloat = 64
    private static let recession: CGFloat = 90
    private static let width: CGFloat = 1100
    private static let height: CGFloat = 360
}
#endif
