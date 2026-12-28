#if os(iOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct PlaylistDetailScreen: View {
    nonisolated enum Order: String, CaseIterable, Identifiable, Sendable {
        case playlist, title, artist, album, dateAdded, playCount

        var id: String { rawValue }

        var title: String {
            switch self {
            case .playlist: String(localized: "Playlist Order")
            case .title: String(localized: "Title")
            case .artist: String(localized: "Artist")
            case .album: String(localized: "Album")
            case .dateAdded: String(localized: "Recently Added")
            case .playCount: String(localized: "Most Played")
            }
        }

        var sort: TrackSort? {
            switch self {
            case .playlist: nil
            case .title: TrackSort(.title)
            case .artist: TrackSort(.artist)
            case .album: TrackSort(.album)
            case .dateAdded: TrackSort(.dateAdded, order: .reverse)
            case .playCount: TrackSort(.playCount, order: .reverse)
            }
        }
    }

    let session: AppModel.Session
    let playlistID: String

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @AppStorage private var storedOrder: String
    @AppStorage(SettingsKey.showsPlaylistSummaries, store: AppProfile.defaults) private var showsSummary = true
    @State private var summaryText: String?
    @State private var entries: [Entry] = []
    @State private var editMode = EditMode.inactive
    @State private var isRenaming = false
    @State private var newName = ""

    init(session: AppModel.Session, playlistID: String) {
        self.session = session
        self.playlistID = playlistID
        _storedOrder = AppStorage(wrappedValue: Order.playlist.rawValue, "\(SettingsKey.mobilePlaylistOrder).\(playlistID)")
    }

    private struct Entry: Identifiable {
        let position: Int
        let row: TrackRow

        var id: Int { position }
    }

    private struct Inputs: Equatable {
        var revision: Int
        var trackIDs: [String]
        var order: Order
    }

    private struct SummaryInputs: Equatable {
        var title: String
        var trackIDs: Set<String>
        var isShown: Bool
    }

    private var playlists: PlaylistsModel { session.playlists }
    private var playback: Playback { session.playback }
    private var summary: PlaylistsModel.Summary? { playlists.all.first { $0.id == playlistID } }
    private var isEditable: Bool { summary?.isReadOnly == false && summary?.mix == nil }
    private var trackIDs: [String] { playlists.tracks(of: playlistID) }
    private var order: Order { editMode.isEditing ? .playlist : Order(rawValue: storedOrder) ?? .playlist }

    var body: some View {
        List {
            if !entries.isEmpty {
                Section {
                    header
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .listSectionSeparator(.hidden)
            }
            Section {
                if isEditable {
                    rows
                        .onMove(perform: moveAction)
                        .onDelete { offsets in remove(offsets) }
                } else {
                    rows
                }
            } footer: {
                if !entries.isEmpty {
                    ListFooter(tracks: entries.map(\.row))
                }
            }
            .listSectionSeparator(.hidden, edges: .bottom)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await app.refreshAndWait() }
        .playlistHeroBar(title: title, hasHero: !entries.isEmpty)
        .environment(\.editMode, $editMode)
        .toolbar {
            if editMode.isEditing {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", systemImage: "checkmark") { setEditing(false) }
                }
            } else {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !entries.isEmpty {
                        SortMenu(selection: $storedOrder, options: Order.self)
                        downloadButton
                    }
                    if isEditable || !entries.isEmpty {
                        playlistMenu
                    }
                }
            }
        }
        .task(id: Inputs(revision: session.content.revision, trackIDs: trackIDs, order: order)) {
            entries = makeEntries(in: order)
        }
        .task(id: SummaryInputs(
            title: title, trackIDs: Set(entries.map(\.row.id)), isShown: showsSummary && !editMode.isEditing
        )) {
            await updateSummary()
        }
        .overlay {
            if entries.isEmpty {
                ContentUnavailableView(
                    "No Songs", systemImage: "music.note.list",
                    description: Text(emptyNote)
                )
            }
        }
        .onChange(of: isEditable && !entries.isEmpty) { _, canEdit in
            if !canEdit { setEditing(false) }
        }
        .onChange(of: summary == nil) { _, isGone in
            if isGone { dismiss() }
        }
        .alert("Playlist Name", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Save") { playlists.rename(playlistID, to: newName) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var title: String {
        guard let summary else { return String(localized: "Playlist") }
        guard summary.mix != nil else { return summary.name }
        return MixShelf.arrange(playlists.all).first { $0.id == playlistID }?.title ?? summary.name
    }

    private var header: some View {
        PlaylistHero(
            title: title,
            badge: summary?.mix == nil ? nil : PlaylistHero.Badge(title: "Made for You", systemImage: "wand.and.stars"),
            details: details, coverIDs: PlaylistArtwork.coverIDs(of: session.content.rows(for: trackIDs)),
            trackIDs: entryTrackIDs, session: session, summary: summaryDisplay
        )
    }

    private var summaryDisplay: PlaylistSummary? {
        guard showsSummary else { return nil }
        return session.playlistSummaries.display(of: playlistID, latest: summaryText, songCount: entries.count)
    }

    private var details: String {
        let seconds = entries.reduce(0) { $0 + $1.row.duration }
        var parts = [
            Formats.count(entries.count, one: String(localized: "song"), many: String(localized: "songs")),
            Formats.totalDuration(seconds: seconds),
        ]
        if let mix = summary?.mix { parts.append(mix.freshness()) }
        return parts.joined(separator: " · ")
    }

    private var playlistMenu: some View {
        CollectionMenu(trackIDs: entryTrackIDs, playback: playback) {
            if isEditable {
                Section {
                    if !entries.isEmpty {
                        Button("Edit Songs", systemImage: "line.3.horizontal") { setEditing(true) }
                    }
                    Button("Rename", systemImage: "pencil") {
                        newName = title
                        isRenaming = true
                    }
                }
            }
        }
    }

    private func updateSummary() async {
        guard showsSummary, !editMode.isEditing, !entries.isEmpty else { return }
        var text: String?
        if let facts = await PlaylistFacts.make(name: title, rows: entries.map(\.row)) {
            text = await session.playlistSummaries.summary(of: playlistID, facts: facts) { words in
                guard !Task.isCancelled else { return }
                withAnimation(Motion.quick) { summaryText = words }
            }
        }
        guard !Task.isCancelled else {
            summaryText = nil
            return
        }
        withAnimation(Motion.standard) { summaryText = text }
    }

    private func setEditing(_ isEditing: Bool) {
        withAnimation {
            editMode = isEditing ? .active : .inactive
            entries = makeEntries(in: order)
        }
    }

    private var rows: some DynamicViewContent {
        ForEach(entries) { entry in
            Button {
                play(from: entry)
            } label: {
                TrackRowView(track: entry.row, session: session)
            }
            .buttonStyle(.plain)
            .trackActions(entry.row, session: session, remove: isEditable ? { remove(entry) } : nil)
            .listRowBackground(Color.clear)
        }
    }

    private var entryTrackIDs: [String] { entries.map { $0.row.id } }

    private var downloadButton: some View {
        KeepOfflineButton(
            isKept: session.downloads.isKept(playlist: playlistID), trackIDs: entries.map { $0.row.id }, downloads: session.downloads
        ) { kept in
            session.downloads.setKept(kept, playlist: playlistID)
        }
    }

    private var emptyNote: String {
        isEditable
            ? String(localized: "Add songs with “Add to Playlist” in their menu.")
            : String(localized: "This playlist is empty.")
    }

    private func makeEntries(in order: Order) -> [Entry] {
        let content = session.content
        var result: [Entry] = []
        for (position, id) in trackIDs.enumerated() {
            if let row = content.row(for: id) {
                result.append(Entry(position: position, row: row))
            }
        }
        guard let sort = order.sort else { return result }
        return result.sorted { sort.compare($0.row, $1.row) == .orderedAscending }
    }

    private func play(from entry: Entry) {
        let index = entries.firstIndex { $0.position == entry.position }
        playback.playOnSelectedDevice(entryTrackIDs, startAt: index)
    }

    private var moveAction: ((IndexSet, Int) -> Void)? {
        guard order == .playlist else { return nil }
        return { offsets, destination in move(offsets, to: destination) }
    }

    private func move(_ offsets: IndexSet, to destination: Int) {
        let ids = trackIDs
        let target = destination < entries.count ? entries[destination].position : ids.count
        let reordered = PlaylistOrder.moving(offsets.map { entries[$0].position }, before: target, in: ids)
        playlists.setTracks(reordered, for: playlistID)
    }

    private func remove(_ entry: Entry) {
        playlists.setTracks(PlaylistOrder.removing([entry.position], from: trackIDs), for: playlistID)
    }

    private func remove(_ offsets: IndexSet) {
        let remaining = PlaylistOrder.removing(offsets.map { entries[$0].position }, from: trackIDs)
        playlists.setTracks(remaining, for: playlistID)
    }
}
#endif

