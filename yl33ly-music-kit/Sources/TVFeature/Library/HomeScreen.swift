#if os(tvOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct HomeScreen: View {
    let session: AppModel.Session
    let smartLists: SmartLists

    @State private var played: [AlbumRow] = []
    @State private var added: [AlbumRow] = []

    private var content: LibraryContent { session.content }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TVMetric.sectionGap) {
                if !played.isEmpty {
                    Shelf(title: "Recently Played") {
                        ForEach(played) { AlbumCard(album: $0, session: session) }
                    }
                }
                mixes
                if !added.isEmpty {
                    Shelf(title: "Recently Added") {
                        ForEach(added) { AlbumCard(album: $0, session: session) }
                    }
                }
                let lists = SmartList.allCases.filter { smartLists.count($0) > 0 }
                if !lists.isEmpty {
                    Shelf(title: "Smart Playlists") {
                        ForEach(lists) { SmartListCard(list: $0, smartLists: smartLists, session: session) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay {
            if content.albums.isEmpty { LibraryPlaceholder(session: session) }
        }
        .task(id: content.revision) { await arrange() }
    }

    @ViewBuilder
    private var mixes: some View {
        let entries = MixShelf.arrange(session.playlists.all, chosen: session.playlists.shelfChoices)
        if !entries.isEmpty {
            Shelf(title: "Made for You") {
                ForEach(entries) { PlaylistCard(playlist: $0.playlist, title: $0.title, session: session) }
            }
        }
    }

    private func arrange() async {
        let recentlyPlayed = await HomeShelves.recentlyPlayed(
            tracks: content.tracks, albums: content.albums, since: content.historyStart, resuming: session.playback.resumePoint
        )
        let recentlyAdded = await HomeShelves.recentlyAdded(content.albums)
        guard !Task.isCancelled else { return }
        played = recentlyPlayed
        added = recentlyAdded
    }
}

struct LibraryPlaceholder: View {
    let session: AppModel.Session

    @Environment(AppModel.self) private var app

    var body: some View {
        if let progress = app.syncProgress {
            VStack(spacing: Spacing.xl) {
                ProgressView()
                Text(verbatim: progress.label)
                    .foregroundStyle(.secondary)
            }
        } else if !session.content.isLoaded {
            ProgressView()
        } else if let error = app.syncError {
            ContentUnavailableView {
                Label("Server Unreachable", systemImage: "wifi.slash")
            } description: {
                Text(verbatim: error)
            } actions: {
                Button("Try Again") { app.refresh() }
            }
        } else {
            ContentUnavailableView {
                Label("No Albums", systemImage: "square.stack")
            } actions: {
                Button("Sync Now") { app.refresh() }
            }
        }
    }
}
#endif
