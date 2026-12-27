#if os(tvOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct AlbumScreen: View {
    let session: AppModel.Session
    let albumID: String

    @State private var discs: [AlbumDisc] = []
    @State private var isReady = false

    private var album: AlbumRow? { session.content.albums.first { $0.id == albumID } }

    var body: some View {
        Group {
            if let album {
                TrackCollection(
                    session: session, title: album.displayName, subtitle: album.artist, year: album.year,
                    sections: sections, isAlbum: true
                ) {
                    CoverView(id: album.coverArt, size: .large, covers: session.covers)
                }
            } else if isReady {
                ContentUnavailableView("Album Not Found", systemImage: "square.stack")
            }
        }
        .task(id: session.content.revision) {
            discs = await Self.discs(of: albumID, in: session.content.tracks)
            isReady = true
        }
    }

    private var sections: [TrackSection] {
        discs.map {
            TrackSection(id: $0.number, title: discs.count > 1 ? String(localized: "Disc \($0.number)") : nil, tracks: $0.tracks)
        }
    }

    @concurrent
    private nonisolated static func discs(of albumID: String, in tracks: [TrackRow]) async -> [AlbumDisc] {
        Discography.discs(albumID: albumID, in: tracks)
    }
}

struct PlaylistScreen: View {
    let session: AppModel.Session
    let playlistID: String

    var body: some View {
        if let playlist = session.playlists.all.first(where: { $0.id == playlistID }) {
            TrackCollection(
                session: session, title: playlist.name, subtitle: playlist.mix?.freshness() ?? "",
                sections: [TrackSection(id: 0, tracks: session.content.rows(for: playlist.trackIDs))]
            ) {
                PlaylistCover(playlist: playlist, session: session)
            }
        } else {
            ContentUnavailableView("Playlist Not Found", systemImage: "music.note.list")
        }
    }
}

struct SmartListScreen: View {
    let session: AppModel.Session
    let list: SmartList
    let smartLists: SmartLists

    var body: some View {
        let ids = smartLists.trackIDs[list] ?? []
        if ids.isEmpty {
            ContentUnavailableView(list.title, systemImage: list.systemImage, description: Text(verbatim: list.emptyDescription))
        } else {
            TrackCollection(
                session: session, title: list.title, sections: [TrackSection(id: 0, tracks: session.content.rows(for: ids))]
            ) {
                SmartListCover(list: list)
            }
        }
    }
}

struct ArtistScreen: View {
    let session: AppModel.Session
    let artistKey: String

    @State private var page: Page?
    @State private var isReady = false
    @Environment(PlayerPresenter.self) private var player

    private nonisolated struct Page: Sendable {
        var artist: ArtistIdentity
        var albums: ArtistAlbums
        var topTracks: [TrackRow]
        var trackIDs: [String]
    }

    var body: some View {
        ScrollView {
            if let page {
                VStack(alignment: .leading, spacing: TVMetric.sectionGap) {
                    header(page)
                    shelves(page)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .overlay {
            if isReady, page == nil {
                ContentUnavailableView("Artist Not Found", systemImage: "music.mic")
            }
        }
        .task(id: session.content.revision) {
            page = await Self.page(for: artistKey, albums: session.content.albums, tracks: session.content.tracks)
            isReady = true
        }
    }

    private func header(_ page: Page) -> some View {
        HStack(spacing: TVMetric.sectionGap) {
            ArtistImage(id: session.content.artistCovers.coverArt(artistKey: artistKey), size: .large, covers: session.covers)
                .frame(width: TVMetric.card, height: TVMetric.card)
            VStack(alignment: .leading, spacing: TVMetric.cardGap) {
                Text(verbatim: page.artist.name.isEmpty ? String(localized: "Unknown Artist") : page.artist.name)
                    .headlineText(size: TextSize.statement)
                    .lineLimit(2)
                PlayButtons(session: session, trackIDs: page.trackIDs)
            }
        }
        .focusSection()
    }

    @ViewBuilder
    private func shelves(_ page: Page) -> some View {
        if !page.topTracks.isEmpty {
            let ids = page.topTracks.map(\.id)
            Shelf(title: "Top Songs") {
                ForEach(Array(page.topTracks.enumerated()), id: \.element.id) { index, track in
                    TrackCard(track: track, session: session) {
                        session.playback.play(trackIDs: ids, startAt: index)
                        player.present()
                    }
                }
            }
        }
        if !page.albums.own.isEmpty {
            Shelf(title: "Albums") {
                ForEach(page.albums.own) { AlbumCard(album: $0, session: session) }
            }
        }
        if !page.albums.appearances.isEmpty {
            Shelf(title: "Appears On") {
                ForEach(page.albums.appearances) { AlbumCard(album: $0, session: session) }
            }
        }
    }

    @concurrent
    private nonisolated static func page(for key: String, albums: [AlbumRow], tracks: [TrackRow]) async -> Page? {
        guard let artist = Discography.artist(key: key, albums: albums, tracks: tracks) else { return nil }
        var found = Discography.albums(of: artist, albums: albums, tracks: tracks)
        found.own = Discography.newestFirst(found.own)
        return Page(
            artist: artist, albums: found, topTracks: Discography.topTracks(of: artist, in: tracks),
            trackIDs: Discography.tracks(of: artist, albums: albums, tracks: tracks).map(\.id)
        )
    }
}
#endif
