#if os(visionOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

struct AlbumsScreen: View {
    let session: AppModel.Session

    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            AlbumGrid(albums: session.content.albums, session: session)
                .padding(Spacing.xl)
        }
        .navigationTitle("Albums")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { TurntableButton() }
            ToolbarItem(placement: .topBarTrailing) { RecordRoomButton() }
        }
        .overlay {
            if session.content.albums.isEmpty {
                if let progress = app.syncProgress {
                    ProgressView(progress.label)
                } else if session.content.isLoaded {
                    ContentUnavailableView("No Albums", systemImage: "square.stack")
                }
            }
        }
    }
}

struct AlbumGrid: View {
    let albums: [AlbumRow]
    let session: AppModel.Session

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: CoverMetric.portrait, maximum: CoverMetric.tileMaximum), spacing: Spacing.xl)],
            spacing: Spacing.xl
        ) {
            ForEach(albums) { album in
                NavigationLink(value: LibraryRoute.album(album)) {
                    AlbumTile(album: album, covers: session.covers)
                        .padding(Spacing.s)
                        .contentShape(.hoverEffect, .rect(cornerRadius: Radius.artwork, style: .continuous))
                        .hoverEffect(.lift)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    let trackIDs = session.playback.albumTrackIDs(album.id)
                    Button("Play", systemImage: "play") { session.playback.play(trackIDs: trackIDs, startAt: 0) }
                    QueueButtons(playback: session.playback, trackIDs: trackIDs)
                }
            }
        }
    }
}

struct QueueButtons: View {
    let playback: Playback
    let trackIDs: [String]

    var body: some View {
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
            playback.playNext(trackIDs)
        }
        Button("Play Last", systemImage: "text.line.last.and.arrowtriangle.forward") {
            playback.enqueue(trackIDs)
        }
    }
}
#endif
