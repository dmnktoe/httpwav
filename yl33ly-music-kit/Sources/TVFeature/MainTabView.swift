#if os(tvOS)
import LibraryStore
import yl33lyMusicCore
import SwiftData
import SwiftUI

struct MainTabView: View {
    let session: AppModel.Session

    @Query(sort: [SortDescriptor(\LibraryPlaylist.sortName), SortDescriptor(\LibraryPlaylist.id)])
    private var playlists: [LibraryPlaylist]

    @State private var tab = Tabs.home
    @State private var smartLists = SmartLists()
    @State private var player = PlayerPresenter()

    private enum Tabs: Hashable {
        case home, nowPlaying, albums, artists, playlists, radio, search, settings
    }

    private var summaries: [PlaylistsModel.Summary] {
        playlists.map {
            PlaylistsModel.Summary(
                id: $0.id, name: $0.name, isReadOnly: $0.isReadOnly, trackIDs: $0.trackIDs, mix: ServerMix(comment: $0.comment)
            )
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: LibrarySection.homeSymbol, value: Tabs.home) {
                stack { HomeScreen(session: session, smartLists: smartLists) }
            }
            Tab("Now Playing", systemImage: "play.circle", value: Tabs.nowPlaying) {
                NowPlayingScreen(session: session)
            }
            Tab(LibrarySection.albums.title, systemImage: LibrarySection.albums.systemImage, value: Tabs.albums) {
                stack { AlbumGridScreen(session: session) }
            }
            Tab(LibrarySection.artists.title, systemImage: LibrarySection.artists.systemImage, value: Tabs.artists) {
                stack { ArtistGridScreen(session: session) }
            }
            Tab(LibrarySection.playlists.title, systemImage: LibrarySection.playlists.systemImage, value: Tabs.playlists) {
                stack { PlaylistGridScreen(session: session, smartLists: smartLists) }
            }
            Tab(LibrarySection.radio.title, systemImage: LibrarySection.radio.systemImage, value: Tabs.radio) {
                stack { RadioScreen(session: session) }
            }
            Tab("Search", systemImage: "magnifyingglass", value: Tabs.search, role: .search) {
                stack { SearchScreen(session: session) }
            }
            Tab("Settings", systemImage: "gearshape", value: Tabs.settings) {
                stack { SettingsScreen(session: session) }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .environment(player)
        .fullScreenCover(isPresented: $player.isPresented) {
            NowPlayingScreen(session: session)
                .noticeOverlay(session.playback.notices)
        }
        .onChange(of: summaries, initial: true) { _, new in
            session.playlists.all = new
        }
        .task(id: session.content.revision) {
            await smartLists.update(from: session.content)
        }
    }

    private func stack<Root: View>(@ViewBuilder _ root: () -> Root) -> TabStack<Root> {
        TabStack(session: session, smartLists: smartLists, root: root)
    }
}
#endif
