#if os(tvOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI

struct AlbumGridScreen: View {
    let session: AppModel.Session

    var body: some View {
        let albums = session.content.browser.albums(genre: nil, artistKey: nil)
        ScrollView {
            CardGrid {
                ForEach(albums) { AlbumCard(album: $0, session: session) }
            }
        }
        .overlay {
            if albums.isEmpty { LibraryPlaceholder(session: session) }
        }
    }
}

struct ArtistGridScreen: View {
    let session: AppModel.Session

    var body: some View {
        let browser = session.content.browser
        let artists = browser.artists(includingFeaturedOnly: false)
        ScrollView {
            CardGrid {
                ForEach(artists) { artist in
                    ArtistCard(
                        key: artist.id, name: artist.name, albumCount: browser.albumCount(artistKey: artist.id), session: session
                    )
                }
            }
        }
        .overlay {
            if artists.isEmpty { LibraryPlaceholder(session: session) }
        }
    }
}

struct PlaylistGridScreen: View {
    let session: AppModel.Session
    let smartLists: SmartLists

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVMetric.sectionGap) {
                Shelf(title: "Smart Playlists") {
                    ForEach(SmartList.allCases) { SmartListCard(list: $0, smartLists: smartLists, session: session) }
                }
                CardGrid {
                    ForEach(session.playlists.all) { PlaylistCard(playlist: $0, title: $0.name, session: session) }
                }
                .focusSection()
            }
        }
    }
}
#endif
