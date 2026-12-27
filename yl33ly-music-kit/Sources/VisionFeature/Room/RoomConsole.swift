#if os(visionOS)
import SwiftUI
import Tokens
import yl33lyMusicCore

struct RoomConsole: View {
    let session: AppModel.Session
    let reshuffle: () -> Void

    var body: some View {
        VStack(spacing: Spacing.m) {
            NowPlayingTitle(playback: session.playback, alignment: .center)
            PlaybackScrubber(playback: session.playback)
            HStack(spacing: Spacing.l) {
                Button("Hang Other Albums", systemImage: "square.grid.3x3.fill", action: reshuffle)
                    .help("Hang Other Albums")
                TransportButtons(playback: session.playback)
                FavoriteButton(session: session)
                RecordRoomButton()
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .padding(Spacing.xl)
        .frame(width: Self.width)
        .glassBackgroundEffect()
    }

    private static let width: CGFloat = 520
}
#endif
