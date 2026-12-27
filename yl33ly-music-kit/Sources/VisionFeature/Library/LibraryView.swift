#if os(visionOS)
import LibraryStore
import NavidromeKit
import SwiftData
import SwiftUI
import yl33lyMusicCore

struct LibraryView: View {
    let session: AppModel.Session

    @Query(sort: [SortDescriptor(\LibraryPlaylist.sortName), SortDescriptor(\LibraryPlaylist.id)])
    private var playlists: [LibraryPlaylist]

    private var summaries: [PlaylistsModel.Summary] {
        playlists.map {
            PlaylistsModel.Summary(
                id: $0.id, name: $0.name, isReadOnly: $0.isReadOnly, trackIDs: $0.trackIDs, mix: ServerMix(comment: $0.comment)
            )
        }
    }

    var body: some View {
        TabView {
            Tab("Albums", systemImage: "square.stack.fill") {
                stack { AlbumsScreen(session: session) }
            }
            Tab("Artists", systemImage: "music.mic") {
                stack { ArtistsScreen(session: session) }
            }
            Tab("Playlists", systemImage: "music.note.list") {
                stack { PlaylistsScreen(session: session) }
            }
            Tab("Favorites", systemImage: "heart.fill") {
                stack { FavoritesScreen(session: session) }
            }
            Tab("Settings", systemImage: "gearshape.fill") {
                stack { SettingsScreen() }
            }
            Tab(role: .search) {
                stack { SearchScreen(session: session) }
            }
        }
        .ornament(visibility: session.playback.track != nil ? .visible : .hidden, attachmentAnchor: .scene(.bottom)) {
            PlayerBar(session: session)
        }
        .onChange(of: summaries, initial: true) { _, new in
            session.playlists.all = new
        }
    }

    private func stack(@ViewBuilder root: () -> some View) -> some View {
        NavigationStack {
            root()
                .navigationDestination(for: LibraryRoute.self) { route in
                    switch route {
                    case .album(let album):
                        AlbumScreen(session: session, album: album)
                    case .artist(let id, let name):
                        ArtistScreen(session: session, artistID: id, name: name)
                    case .playlist(let id):
                        PlaylistScreen(session: session, playlistID: id)
                    }
                }
        }
    }
}

enum LibraryRoute: Hashable {
    case album(AlbumRow)
    case artist(id: String, name: String)
    case playlist(String)
}
#endif
