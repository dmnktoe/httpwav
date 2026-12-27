#if os(iOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

nonisolated protocol SortOption: CaseIterable, Identifiable, RawRepresentable<String> where AllCases: RandomAccessCollection {
    var title: String { get }
    var systemImage: String { get }
}

nonisolated extension AlbumGridScreen.Order: SortOption {
    var systemImage: String {
        switch self {
        case .artist: "music.mic"
        case .name: "square.stack"
        case .year: "calendar"
        case .dateAdded: "clock"
        }
    }
}

nonisolated extension TrackListScreen.Order: SortOption {
    var systemImage: String {
        switch self {
        case .title: "music.note"
        case .artist: "music.mic"
        case .album: "square.stack"
        case .dateAdded: "clock"
        case .playCount: "chart.bar"
        }
    }
}

nonisolated extension PlaylistDetailScreen.Order: SortOption {
    var systemImage: String {
        switch self {
        case .playlist: "music.note.list"
        case .title: "music.note"
        case .artist: "music.mic"
        case .album: "square.stack"
        case .dateAdded: "clock"
        case .playCount: "chart.bar"
        }
    }
}

nonisolated extension FavoritesArrangement.Order: SortOption {
    var systemImage: String {
        switch self {
        case .dateStarred: "heart"
        case .title: "music.note"
        case .artist: "music.mic"
        case .album: "square.stack"
        case .playCount: "chart.bar"
        }
    }
}

struct SortPicker<Option: SortOption>: View {
    @Binding var selection: String
    let options: Option.Type

    var body: some View {
        Picker("Sort By", systemImage: SortMenu<Option>.systemImage, selection: $selection) {
            ForEach(options.allCases) { option in
                Label(option.title, systemImage: option.systemImage).tag(option.rawValue)
            }
        }
    }
}

struct SortMenu<Option: SortOption>: View {
    @Binding var selection: String
    let options: Option.Type

    static var systemImage: String { "line.3.horizontal.decrease" }

    var body: some View {
        Menu("Sort", systemImage: Self.systemImage) {
            SortPicker(selection: $selection, options: options)
        }
    }
}

struct CollectionMenu<Actions: View>: View {
    let trackIDs: [String]
    let playback: Playback
    @ViewBuilder var actions: Actions

    var body: some View {
        Menu("More", systemImage: "ellipsis") {
            if !trackIDs.isEmpty {
                Section {
                    Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") {
                        playback.playNext(trackIDs)
                    }
                    Button("Play Last", systemImage: "text.line.last.and.arrowtriangle.forward") {
                        playback.enqueue(trackIDs)
                    }
                }
            }
            actions
        }
    }
}

struct ShuffleToolbarButton: View {
    let playback: Playback
    let trackIDs: () -> [String]

    var body: some View {
        Button("Shuffle", systemImage: "shuffle") { playback.playShuffled(trackIDs()) }
    }
}

struct LibraryEmptyState: View {
    let query: String
    let title: LocalizedStringKey
    let systemImage: String
    var description: LocalizedStringKey?

    var body: some View {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView(title, systemImage: systemImage, description: description.map { Text($0) })
                .symbolDrawing()
        } else {
            ContentUnavailableView.search(text: query)
        }
    }
}

struct LibraryRow<Artwork: View>: View {
    let title: String
    @ViewBuilder let artwork: Artwork

    var body: some View {
        HStack(spacing: Spacing.m) {
            artwork
                .frame(width: CoverMetric.row, height: CoverMetric.row)
            Text(verbatim: title)
                .lineLimit(1)
        }
    }
}

struct GenreGrid: View {
    let genres: [GenreTile]

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        LazyVGrid(
            columns: GridColumns.items(sizeClass == .regular ? Self.regularColumns : Self.compactColumns, spacing: Spacing.m),
            spacing: Spacing.m
        ) {
            ForEach(genres) { genre in
                NavigationLink(value: MobileRoute.genre(genre.name)) {
                    GenreTileView(genre: genre)
                }
                .buttonStyle(PressStyle())
            }
        }
        .preparesGenreArtwork(genres)
    }

    private static let compactColumns = 2
    private static let regularColumns = 4
}

extension View {
    @ViewBuilder
    func librarySearch(_ query: Binding<String>, prompt: LocalizedStringKey?) -> some View {
        if let prompt {
            searchable(text: query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
                .autocorrectionDisabled()
        } else {
            self
        }
    }
}
#endif
