#if os(visionOS)
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

struct SearchScreen: View {
    let session: AppModel.Session

    @State private var query = ""
    @State private var results = LibrarySearch.Results()

    private struct Inputs: Equatable {
        var query: String
        var revision: Int
    }

    var body: some View {
        Group {
            if query.isEmpty {
                ContentUnavailableView("Search", systemImage: "magnifyingglass")
            } else if results.isEmpty, results.query == query {
                ContentUnavailableView.search(text: query)
            } else {
                VStack(spacing: 0) {
                    if !results.albums.isEmpty { albums }
                    TrackList(tracks: results.tracks, session: session)
                }
            }
        }
        .navigationTitle("Search")
        .searchable(text: $query)
        .task(id: Inputs(query: query, revision: session.content.revision)) {
            try? await Task.sleep(for: Self.typingPause)
            guard !Task.isCancelled else { return }
            let found = await LibrarySearch.run(query, tracks: session.content.tracks, albums: session.content.albums)
            guard !Task.isCancelled else { return }
            results = found
        }
    }

    private var albums: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Spacing.l) {
                ForEach(results.albums) { album in
                    NavigationLink(value: LibraryRoute.album(album)) {
                        SearchAlbumTile(album: album, covers: session.covers)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.xl)
        }
        .frame(height: Self.shelfHeight)
    }

    private static let typingPause: Duration = .milliseconds(150)
    private static let shelfHeight: CGFloat = CoverMetric.shelf + 72
}
#endif
