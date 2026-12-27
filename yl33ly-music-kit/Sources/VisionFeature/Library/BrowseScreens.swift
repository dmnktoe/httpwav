#if os(visionOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

struct ArtistsScreen: View {
    let session: AppModel.Session

    var body: some View {
        let artists = session.content.browser.artists(includingFeaturedOnly: false)
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: CoverMetric.tileMinimum, maximum: CoverMetric.portrait), spacing: Spacing.xl)],
                spacing: Spacing.xl
            ) {
                ForEach(artists) { artist in
                    NavigationLink(value: LibraryRoute.artist(id: artist.id, name: artist.name)) {
                        VStack(spacing: Spacing.s) {
                            ArtistImage(
                                id: session.content.artistCovers.coverArt(artistKey: artist.id), size: .grid, covers: session.covers
                            )
                            Text(verbatim: artist.name)
                                .font(CardFont.title)
                                .lineLimit(1)
                        }
                        .padding(Spacing.s)
                        .contentShape(.hoverEffect, .rect(cornerRadius: Radius.artwork, style: .continuous))
                        .hoverEffect(.lift)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Spacing.xl)
        }
        .navigationTitle("Artists")
        .overlay {
            if artists.isEmpty, session.content.isLoaded {
                ContentUnavailableView("No Artists", systemImage: "music.mic")
            }
        }
    }
}

struct ArtistScreen: View {
    let session: AppModel.Session
    let artistID: String
    let name: String

    var body: some View {
        ScrollView {
            AlbumGrid(albums: session.content.browser.albums(genre: nil, artistKey: artistID), session: session)
                .padding(Spacing.xl)
        }
        .navigationTitle(Text(verbatim: name))
    }
}

struct PlaylistsScreen: View {
    let session: AppModel.Session

    var body: some View {
        List(session.playlists.all) { playlist in
            NavigationLink(value: LibraryRoute.playlist(playlist.id)) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: playlist.name)
                    Text(verbatim: Formats.songCount(playlist.trackIDs.count))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Playlists")
        .overlay {
            if session.playlists.all.isEmpty, session.content.isLoaded {
                ContentUnavailableView("No Playlists", systemImage: "music.note.list")
            }
        }
    }
}

struct PlaylistScreen: View {
    let session: AppModel.Session
    let playlistID: String

    var body: some View {
        let tracks = session.content.rows(for: session.playlists.tracks(of: playlistID))
        TrackList(tracks: tracks, session: session)
            .navigationTitle(Text(verbatim: session.playlists.all.first { $0.id == playlistID }?.name ?? ""))
            .overlay {
                if tracks.isEmpty {
                    ContentUnavailableView("No Songs", systemImage: "music.note.list")
                }
            }
    }
}

struct FavoritesScreen: View {
    let session: AppModel.Session

    @State private var tracks: [TrackRow] = []

    var body: some View {
        TrackList(tracks: tracks, session: session)
            .navigationTitle("Favorites")
            .overlay {
                if tracks.isEmpty, session.content.isLoaded {
                    ContentUnavailableView(
                        "No Favorites", systemImage: "heart", description: Text(SmartList.favorites.emptyDescription)
                    )
                }
            }
            .task(id: session.content.revision) {
                let content = session.content
                tracks = content.rows(for: SmartList.favorites.trackIDs(in: content.tracks, playedSince: content.historyStart))
            }
    }
}
#endif
