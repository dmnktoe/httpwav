#if os(tvOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct CardLabel<Artwork: View>: View {
    let title: String
    let detail: String
    var alignment: HorizontalAlignment = .leading
    @ViewBuilder let artwork: Artwork

    var body: some View {
        VStack(alignment: alignment, spacing: Spacing.m) {
            artwork
                .hoverEffect(.highlight)
            VStack(alignment: alignment, spacing: Spacing.xxs) {
                Text(verbatim: title)
                    .font(.callout.weight(.semibold))
                Text(verbatim: detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    func cardArtwork() -> some View {
        clipShape(.rect(cornerRadius: TVMetric.cardRadius, style: .continuous))
    }
}

struct AlbumCard: View {
    let album: AlbumRow
    let session: AppModel.Session

    private var playback: Playback { session.playback }

    var body: some View {
        NavigationLink(value: TVRoute.album(album.id)) {
            CardLabel(title: album.displayName, detail: album.artist) {
                CoverView(id: album.coverArt, size: .grid, covers: session.covers)
                    .cardArtwork()
            }
        }
        .buttonStyle(.borderless)
        .contextMenu {
            CollectionMenu(session: session) { playback.albumTrackIDs(album.id) }
        }
    }
}

struct ArtistCard: View {
    let key: String
    let name: String
    let albumCount: Int
    let session: AppModel.Session

    var body: some View {
        NavigationLink(value: TVRoute.artist(key)) {
            CardLabel(
                title: name.isEmpty ? String(localized: "Unknown Artist") : name,
                detail: Formats.count(albumCount, one: String(localized: "album"), many: String(localized: "albums")),
                alignment: .center
            ) {
                ArtistImage(id: session.content.artistCovers.coverArt(artistKey: key), size: .grid, covers: session.covers)
            }
        }
        .buttonStyle(.borderless)
        .buttonBorderShape(.circle)
    }
}

struct PlaylistCard: View {
    let playlist: PlaylistsModel.Summary
    let title: String
    let session: AppModel.Session

    var body: some View {
        NavigationLink(value: TVRoute.playlist(playlist.id)) {
            CardLabel(title: title, detail: playlist.mix?.freshness() ?? Formats.songCount(playlist.trackIDs.count)) {
                PlaylistCover(playlist: playlist, session: session)
                    .cardArtwork()
            }
        }
        .buttonStyle(.borderless)
        .contextMenu {
            CollectionMenu(session: session) { playlist.trackIDs }
        }
    }
}

struct PlaylistCover: View {
    let playlist: PlaylistsModel.Summary
    let session: AppModel.Session

    var body: some View {
        if let mix = playlist.mix {
            SymbolCover(systemImage: mix.systemImage, tint: mix.tint.readable.color)
        } else {
            PlaylistArtwork(coverIDs: coverIDs, covers: session.covers)
        }
    }

    private var coverIDs: [String] {
        PlaylistArtwork.coverIDs(of: session.content.rows(for: playlist.trackIDs.prefix(Self.sampledTracks)))
    }

    private static let sampledTracks = 24
}

struct SmartListCard: View {
    let list: SmartList
    let smartLists: SmartLists
    let session: AppModel.Session

    var body: some View {
        NavigationLink(value: TVRoute.smartList(list)) {
            CardLabel(title: list.title, detail: Formats.songCount(smartLists.count(list))) {
                SmartListCover(list: list)
                    .cardArtwork()
            }
        }
        .buttonStyle(.borderless)
        .contextMenu {
            CollectionMenu(session: session) { smartLists.trackIDs[list] ?? [] }
        }
    }
}

struct SmartListCover: View {
    let list: SmartList

    var body: some View {
        SymbolCover(systemImage: list.systemImage, tint: list == .favorites ? Palette.favorite : Palette.idle)
    }
}

struct SymbolCover: View {
    let systemImage: String
    let tint: Color

    var body: some View {
        Rectangle()
            .fill(tint.gradient)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(systemName: systemImage)
                    .font(.system(size: Self.symbolSize, weight: .medium))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }

    private static let symbolSize: CGFloat = 88
}

struct TrackCard: View {
    let track: TrackRow
    let session: AppModel.Session
    let play: () -> Void

    var body: some View {
        Button(action: play) {
            CardLabel(title: track.title, detail: track.artist) {
                CoverView(id: track.coverArt, size: .grid, covers: session.covers)
                    .cardArtwork()
            }
        }
        .buttonStyle(.borderless)
        .contextMenu {
            TrackMenu(track: track, session: session)
        }
    }
}

extension AlbumRow {
    var displayName: String {
        name.isEmpty ? String(localized: "Unknown Album") : name
    }
}
#endif
