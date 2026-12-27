#if os(visionOS)
import DesignSystem
import LibraryStore
import SwiftUI
import yl33lyMusicCore

struct TrackList: View {
    let tracks: [TrackRow]
    let session: AppModel.Session
    var numbersTracks = false

    private struct Entry: Identifiable {
        let id: Int
        let track: TrackRow
    }

    private var playback: Playback { session.playback }

    var body: some View {
        List(tracks.enumerated().map { Entry(id: $0.offset, track: $0.element) }) { entry in
            Button {
                play(entry)
            } label: {
                TrackLabel(
                    track: entry.track, covers: session.covers,
                    leading: numbersTracks ? .number(entry.track.trackNumber) : .artwork,
                    isCurrent: playback.track?.id == entry.track.id
                )
            }
            .contextMenu {
                QueueButtons(playback: playback, trackIDs: [entry.track.id])
                Button(
                    entry.track.isStarred ? "Remove from Favorites" : "Add to Favorites",
                    systemImage: entry.track.isStarred ? "heart.slash" : "heart"
                ) {
                    session.content.setStarred(!entry.track.isStarred, for: [entry.track.id])
                }
            }
        }
        .listStyle(.plain)
    }

    private func play(_ entry: Entry) {
        if playback.track?.id == entry.track.id {
            playback.togglePlayPause()
        } else {
            playback.play(trackIDs: tracks.map(\.id), startAt: entry.id)
        }
    }
}
#endif
