#if os(visionOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

struct AlbumScreen: View {
    let session: AppModel.Session
    let album: AlbumRow

    @State private var tracks: [TrackRow] = []

    private var playback: Playback { session.playback }

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.xxl) {
            VStack(alignment: .leading, spacing: Spacing.l) {
                PeekingRecord(coverID: album.coverArt, covers: session.covers, isOut: playback.isPlaying(albumID: album.id))
                Text(verbatim: album.name)
                    .font(.title.weight(.semibold))
                NavigationLink(value: LibraryRoute.artist(id: album.artistKey, name: album.artist)) {
                    Text(verbatim: album.artist)
                }
                .buttonStyle(.bordered)
                PlayShuffleButtons {
                    playback.setShuffled(false)
                    playback.play(trackIDs: tracks.map(\.id), startAt: 0)
                } shuffle: {
                    playback.setShuffled(true)
                    playback.play(trackIDs: tracks.map(\.id))
                }
                .disabled(tracks.isEmpty)
            }
            .frame(width: CoverMetric.heroMaximum)
            TrackList(tracks: tracks, session: session, numbersTracks: true)
        }
        .padding(Spacing.xl)
        .navigationTitle(Text(verbatim: album.name))
        .task(id: session.content.revision) {
            tracks = session.content.rows(for: playback.albumTrackIDs(album.id))
        }
    }
}

private struct PeekingRecord: View {
    let coverID: String?
    let covers: CoverArtCache
    let isOut: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CoverView(id: coverID, size: .large, covers: covers)
            .clipShape(.rect(cornerRadius: Radius.artwork, style: .continuous))
            .elevation(.artwork)
            .offset(z: Self.lift)
            .background(alignment: .trailing) {
                Circle()
                    .fill(RadialGradient(
                        colors: [Color(white: 0.16), Color(white: 0.04), Color(white: 0.1)],
                        center: .center, startRadius: 0, endRadius: CoverMetric.heroMaximum / 2
                    ))
                    .padding(Spacing.m)
                    .offset(x: isOut ? Self.peek : 0)
                    .animation(reduceMotion ? nil : .smooth(duration: Self.duration), value: isOut)
                    .accessibilityHidden(true)
            }
            .padding(.trailing, Self.peek)
    }

    private static let lift: CGFloat = 24
    private static let peek: CGFloat = 48
    private static let duration = 0.7
}
#endif
