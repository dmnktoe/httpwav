#if os(visionOS)
import DesignSystem
import SwiftUI
import Tokens
import yl33lyMusicCore

struct PlayerBar: View {
    let session: AppModel.Session

    @State private var showsQueue = false

    private var playback: Playback { session.playback }

    var body: some View {
        HStack(spacing: Spacing.xl) {
            CoverView(id: playback.coverID, size: .grid, covers: session.covers)
                .frame(width: Self.cover, height: Self.cover)
                .clipShape(.rect(cornerRadius: Radius.tile, style: .continuous))
            NowPlayingTitle(playback: playback)
                .frame(width: Self.title, alignment: .leading)
            TransportButtons(playback: playback)
            PlaybackScrubber(playback: playback)
                .frame(width: Self.scrubber)
            HStack(spacing: Spacing.s) {
                FavoriteButton(session: session)
                PlaybackModeButtons(playback: playback)
                Button("Playing Next", systemImage: "list.bullet") { showsQueue = true }
                    .popover(isPresented: $showsQueue) {
                        QueueView(session: session)
                    }
                TurntableButton()
                RecordRoomButton()
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
        .glassBackgroundEffect()
    }

    private static let cover: CGFloat = 60
    private static let title: CGFloat = 200
    private static let scrubber: CGFloat = 320
}

struct QueueView: View {
    let session: AppModel.Session

    var body: some View {
        let upcoming = Array(session.playback.queue.upcoming.prefix(Self.limit))
        List(upcoming) { entry in
            if let track = session.content.row(for: entry.trackID) {
                Button {
                    session.playback.jump(to: entry.id)
                } label: {
                    TrackLabel(track: track, covers: session.covers)
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if upcoming.isEmpty {
                ContentUnavailableView("No Upcoming Songs", systemImage: "list.bullet")
            }
        }
        .frame(width: Self.width, height: Self.height)
    }

    private static let limit = 100
    private static let width: CGFloat = 460
    private static let height: CGFloat = 560
}
#endif
