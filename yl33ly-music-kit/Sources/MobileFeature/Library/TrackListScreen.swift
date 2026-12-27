#if os(iOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct TrackListScreen: View {
    enum Source {
        case library
        case smartList(SmartList, SmartLists)
        case smartPlaylist(String)
        case selection([String])
    }

    nonisolated enum Order: String, CaseIterable, Identifiable, Sendable {
        case title, artist, album, dateAdded, playCount

        var id: String { rawValue }

        var title: String {
            switch self {
            case .title: String(localized: "Title")
            case .artist: String(localized: "Artist")
            case .album: String(localized: "Album")
            case .dateAdded: String(localized: "Recently Added")
            case .playCount: String(localized: "Most Played")
            }
        }

        nonisolated func letterKey(_ track: TrackRow) -> String? {
            switch self {
            case .title: track.sortTitle
            case .artist: track.artistSort
            case .album: track.albumSort
            case .dateAdded, .playCount: nil
            }
        }

        var sort: TrackSort {
            switch self {
            case .title: TrackSort(.title)
            case .artist: TrackSort(.artist)
            case .album: TrackSort(.album)
            case .dateAdded: TrackSort(.dateAdded, order: .reverse)
            case .playCount: TrackSort(.playCount, order: .reverse)
            }
        }
    }

    let session: AppModel.Session
    let title: String
    let source: Source

    @AppStorage(SettingsKey.mobileTrackOrder) private var storedOrder = Order.title.rawValue
    @State private var rows: [TrackRow] = []
    @State private var sections: [LetterSection<TrackRow>] = []
    @State private var isReady = false
    @State private var isFiltered = false
    @State private var query = ""

    private struct Inputs: Equatable {
        var revision: Int
        var order: String
        var trackIDs: [String]
        var query: String
    }

    private var playback: Playback { session.playback }

    private var sourceTrackIDs: [String] {
        switch source {
        case .library: []
        case .smartList(let list, let lists): lists.trackIDs[list] ?? []
        case .smartPlaylist(let id): session.smartPlaylists.trackIDs[id] ?? []
        case .selection(let ids): ids
        }
    }

    private var smartPlaylistID: String? {
        if case .smartPlaylist(let id) = source { return id }
        return nil
    }

    private var shownTitle: String {
        guard let id = smartPlaylistID, let definition = session.smartPlaylists.definition(id) else { return title }
        return definition.name
    }

    private var isLibrary: Bool {
        if case .library = source { true } else { false }
    }

    var body: some View {
        if isLibrary {
            list
                .librarySearch($query, prompt: "Search Songs")
                .navigationTitle(shownTitle)
        } else {
            list
                .scrollContentBackground(.hidden)
                .playlistHeroBar(title: shownTitle, hasHero: !rows.isEmpty)
        }
    }

    private var hero: some View {
        PlaylistHero(
            title: shownTitle, details: details, coverIDs: PlaylistArtwork.coverIDs(of: rows),
            trackIDs: rows.map(\.id), session: session
        )
    }

    private var details: String {
        [
            Formats.count(rows.count, one: String(localized: "song"), many: String(localized: "songs")),
            Formats.totalDuration(seconds: rows.reduce(0) { $0 + $1.duration })
        ].joined(separator: " · ")
    }

    private var list: some View {
        List {
            if !rows.isEmpty, !isLibrary {
                Section {
                    hero
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .listSectionSeparator(.hidden)
            }
            if sections.isEmpty {
                Section {
                    TrackRows(rows: rows, session: session)
                        .listRowBackground(isLibrary ? nil : Color.clear)
                } footer: {
                    if !rows.isEmpty {
                        ListFooter(tracks: rows)
                    }
                }
                .listSectionSeparator(.hidden, edges: .bottom)
            } else {
                ForEach(Array(zip(sections, sectionOffsets)), id: \.0.id) { section, offset in
                    Section {
                        TrackRows(rows: section.items, session: session, queue: rows, offset: offset)
                    } header: {
                        LetterHeader(letter: section.letter)
                    }
                    .sectionIndexLabel(section.letter)
                }
                Section {
                } footer: {
                    ListFooter(tracks: rows)
                }
            }
        }
        .id(isFiltered)
        .listStyle(.plain)
        .listSectionIndexVisibility(.visible)
        .toolbar {
            if isLibrary {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShuffleToolbarButton(playback: playback) { rows.map(\.id) }
                        .disabled(isReady && rows.isEmpty)
                    SortMenu(selection: $storedOrder, options: Order.self)
                }
            } else if !rows.isEmpty || smartPlaylistID != nil {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !rows.isEmpty {
                        downloadButton
                    }
                    CollectionMenu(trackIDs: rows.map(\.id), playback: playback) {
                        if let id = smartPlaylistID {
                            Button("Edit", systemImage: "slider.horizontal.3") { session.smartPlaylists.edit(id) }
                        }
                    }
                }
            }
        }
        .task(id: Inputs(revision: session.content.revision, order: storedOrder, trackIDs: sourceTrackIDs, query: query)) {
            await arrange()
        }
        .overlay {
            if !isReady {
                ProgressView()
            } else if rows.isEmpty {
                emptyState
            }
        }
    }

    @ViewBuilder
    private var downloadButton: some View {
        let downloads = session.downloads
        switch source {
        case .smartList(let list, _):
            KeepOfflineButton(isKept: downloads.isKept(smartList: list), trackIDs: rows.map(\.id), downloads: downloads) { kept in
                downloads.setKept(kept, smartList: list)
            }
        case .smartPlaylist(let id):
            KeepOfflineButton(isKept: downloads.isKept(smartPlaylist: id), trackIDs: rows.map(\.id), downloads: downloads) { kept in
                downloads.setKept(kept, smartPlaylist: id)
            }
        case .library, .selection:
            EmptyView()
        }
    }

    private func arrange() async {
        switch source {
        case .library:
            let order = Order(rawValue: storedOrder) ?? .title
            let arranged = await Self.arranged(session.content.tracks, order: order, query: query)
            guard !Task.isCancelled else { return }
            isFiltered = !query.isEmpty
            rows = arranged.rows
            sections = arranged.sections
        case .smartList, .smartPlaylist, .selection:
            rows = session.content.rows(for: sourceTrackIDs)
            sections = []
        }
        isReady = true
    }

    @ViewBuilder
    private var emptyState: some View {
        switch source {
        case .library, .selection:
            LibraryEmptyState(query: query, title: "No Songs", systemImage: "music.note")
        case .smartList(let list, _):
            ContentUnavailableView(list.title, systemImage: list.systemImage, description: Text(list.emptyDescription))
        case .smartPlaylist:
            ContentUnavailableView(
                shownTitle, systemImage: SmartPlaylists.systemImage,
                description: Text("No songs match the rules of this smart playlist.")
            )
        }
    }

    private var sectionOffsets: [Int] {
        var offsets: [Int] = []
        var running = 0
        for section in sections {
            offsets.append(running)
            running += section.items.count
        }
        return offsets
    }

    @concurrent
    private nonisolated static func arranged(
        _ tracks: [TrackRow], order: Order, query: String
    ) async -> (rows: [TrackRow], sections: [LetterSection<TrackRow>]) {
        let sorted = TrackFilter(search: query).apply(to: tracks).sorted(using: order.sort)
        guard let first = sorted.first, order.letterKey(first) != nil else { return (sorted, []) }
        let sections = LetterIndex.sections(sorted) { order.letterKey($0) ?? "" }
        return (sections.flatMap(\.items), sections)
    }
}
#endif

