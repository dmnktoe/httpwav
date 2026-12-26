#if os(tvOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI

struct CollectionMenu: View {
    let session: AppModel.Session
    let trackIDs: () -> [String]

    @Environment(PlayerPresenter.self) private var player

    private var playback: Playback { session.playback }

    var body: some View {
        Button("Play", systemImage: "play") {
            playback.playInOrder(trackIDs())
            player.present()
        }
        Button("Shuffle", systemImage: "shuffle") {
            playback.playShuffled(trackIDs())
            player.present()
        }
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") { playback.playNext(trackIDs()) }
        Button("Play Last", systemImage: "text.line.last.and.arrowtriangle.forward") { playback.enqueue(trackIDs()) }
    }
}

struct TrackMenu: View {
    let track: TrackRow
    let session: AppModel.Session

    @Environment(Navigator.self) private var navigator

    private var isStarred: Bool { session.content.row(for: track.id)?.isStarred ?? track.isStarred }

    var body: some View {
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") { session.playback.playNext([track.id]) }
        Button("Play Last", systemImage: "text.line.last.and.arrowtriangle.forward") { session.playback.enqueue([track.id]) }
        Button(isStarred ? "Remove from Favorites" : "Add to Favorites", systemImage: isStarred ? "heart.slash" : "heart") {
            session.content.setStarred(!isStarred, for: [track.id])
        }
        if let albumID = track.albumID {
            Button("Go to Album", systemImage: "square.stack") { navigator.show(.album(albumID)) }
        }
        Button("Go to Artist", systemImage: "music.mic") { navigator.show(.artist(track.albumArtistKey)) }
    }
}
#endif
