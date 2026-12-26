#if os(tvOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI

struct SearchScreen: View {
    let session: AppModel.Session

    @State private var text = ""
    @State private var found = LibrarySearch.Results()
    @Environment(PlayerPresenter.self) private var player

    private struct Inputs: Equatable {
        let query: String
        let revision: Int
        let playlists: [LibrarySearch.Playlist]
    }

    private static let cardLimit = 30

    var body: some View {
        let inputs = Inputs(
            query: text.trimmingCharacters(in: .whitespaces), revision: session.content.revision,
            playlists: session.playlists.all.map { LibrarySearch.Playlist(id: $0.id, name: $0.name) }
        )
        ScrollView {
            VStack(alignment: .leading, spacing: TVMetric.sectionGap) {
                results
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay {
            if inputs.query.isEmpty {
                ContentUnavailableView(
                    "Search Your Library", systemImage: "magnifyingglass",
                    description: Text("Find artists, albums and songs, even without a connection to the server.")
                )
            } else if found.query == inputs.query, found.isEmpty {
                ContentUnavailableView.search(text: inputs.query)
            }
        }
        .searchable(text: $text, prompt: "Search Library")
        .task(id: inputs) {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let result = await LibrarySearch.run(
                inputs.query, tracks: session.content.tracks, albums: session.content.albums, playlists: inputs.playlists
            )
            guard !Task.isCancelled else { return }
            found = result
        }
    }

    @ViewBuilder
    private var results: some View {
        let tracks = found.tracks.prefix(Self.cardLimit)
        let playlists = session.playlists.all.filter { summary in found.playlists.contains { $0.id == summary.id } }
        if !found.artists.isEmpty {
            Shelf(title: "Artists") {
                ForEach(found.artists.prefix(Self.cardLimit)) {
                    ArtistCard(key: $0.id, name: $0.name, albumCount: $0.albumCount, session: session)
                }
            }
        }
        if !found.albums.isEmpty {
            Shelf(title: "Albums") {
                ForEach(found.albums.prefix(Self.cardLimit)) { AlbumCard(album: $0, session: session) }
            }
        }
        if !tracks.isEmpty {
            Shelf(title: "Songs") {
                ForEach(tracks) { track in
                    TrackCard(track: track, session: session) {
                        session.playback.play(trackIDs: [track.id])
                        player.present()
                    }
                }
            }
        }
        if !playlists.isEmpty {
            Shelf(title: "Playlists") {
                ForEach(playlists) { PlaylistCard(playlist: $0, title: $0.name, session: session) }
            }
        }
    }
}
#endif
