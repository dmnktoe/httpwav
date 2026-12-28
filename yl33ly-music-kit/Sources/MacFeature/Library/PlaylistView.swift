#if os(macOS)
import LibraryStore
import yl33lyMusicCore
import SwiftData
import SwiftUI
import Tokens

struct PlaylistView: View {
    let playlistID: String
    let session: AppModel.Session

    @Query private var playlists: [LibraryPlaylist]
    @State private var sort: TrackSort?
    @AppStorage(SettingsKey.showPlaylistHeader, store: AppProfile.defaults) private var showsHeader = true
    @AppStorage(SettingsKey.showsPlaylistSummaries, store: AppProfile.defaults) private var showsSummary = true
    @State private var summary: String?
    @Environment(\.undoManager) private var undoManager

    init(playlistID: String, session: AppModel.Session) {
        self.playlistID = playlistID
        self.session = session
        _playlists = Query(filter: #Predicate<LibraryPlaylist> { $0.id == playlistID })
        _sort = State(initialValue: Self.storedSort(for: playlistID))
    }

    private var model: PlaylistsModel { session.playlists }

    private var trackIDs: [String] {
        model.pendingTracks[playlistID] ?? playlists.first?.trackIDs ?? []
    }

    private var canEdit: Bool { playlists.first.map { !$0.isReadOnly } ?? false }

    var body: some View {
        VStack(spacing: 0) {
            PlaylistHeader(
                title: playlists.first?.name ?? "",
                trackIDs: trackIDs, session: session, collection: .playlist(playlistID),
                note: summaryDisplay
            )
            .collapsible(isShown: showsHeader, height: HeaderMetrics.height)
            list
        }
        .environment(\.offersPlaylistHeader, true)
        .animation(CollapsibleHeader.motion, value: showsHeader)
        .task(id: SummaryInputs(
            name: playlists.first?.name ?? "", trackIDs: Set(trackIDs), isShown: showsHeader && showsSummary,
            isLoaded: session.content.isLoaded
        )) {
            await updateSummary()
        }
    }

    private var summaryDisplay: PlaylistSummary? {
        guard showsSummary else { return nil }
        let songCount = session.content.isLoaded ? session.content.rows(for: trackIDs).count : trackIDs.count
        return session.playlistSummaries.display(of: playlistID, latest: summary, songCount: songCount)
    }

    private struct SummaryInputs: Equatable {
        var name: String
        var trackIDs: Set<String>
        var isShown: Bool
        var isLoaded: Bool
    }

    private func updateSummary() async {
        guard showsHeader, showsSummary, session.content.isLoaded, let name = playlists.first?.name else { return }
        var text: String?
        if let facts = await PlaylistFacts.make(name: name, rows: session.content.rows(for: trackIDs)) {
            text = await session.playlistSummaries.summary(of: playlistID, facts: facts) { words in
                guard !Task.isCancelled else { return }
                withAnimation(Motion.quick) { summary = words }
            }
        }
        guard !Task.isCancelled else {
            summary = nil
            return
        }
        withAnimation(Motion.standard) { summary = text }
    }

    private var list: some View {
        NumberedTrackList(
            trackIDs: trackIDs, session: session, sort: $sort,
            editing: canEdit ? TrackOrderEditing(move: { move($0, before: $1) }, remove: { remove($0) }) : nil
        ) {
            ContentUnavailableView(
                "Empty Playlist", systemImage: "music.note.list",
                description: Text(canEdit
                    ? String(localized: "Drag songs from the library onto the playlist, or choose “Add to Playlist”.")
                    : String(localized: "This playlist is managed by the server."))
            )
        }
        .onChange(of: sort) { _, new in Self.store(new, for: playlistID) }
    }

    // MARK: - Editing

    private func move(_ positions: [Int], before destination: Int) {
        model.setTracks(
            PlaylistOrder.moving(positions, before: destination, in: trackIDs), for: playlistID, undoManager: undoManager
        )
    }

    private func remove(_ positions: [Int]) {
        model.setTracks(PlaylistOrder.removing(positions, from: trackIDs), for: playlistID, undoManager: undoManager)
    }

    // MARK: - Remembering the sort order

    private static func storedSort(for id: String) -> TrackSort? {
        guard let stored = (AppProfile.defaults.dictionary(forKey: SettingsKey.playlistSort) as? [String: String])?[id] else { return nil }
        let descending = stored.hasPrefix("-")
        return TrackSortField(rawValue: descending ? String(stored.dropFirst()) : stored)
            .map { TrackSort($0, order: descending ? .reverse : .forward) }
    }

    private static func store(_ sort: TrackSort?, for id: String) {
        var all = AppProfile.defaults.dictionary(forKey: SettingsKey.playlistSort) as? [String: String] ?? [:]
        all[id] = sort.map { ($0.order == .reverse ? "-" : "") + $0.field.rawValue }
        AppProfile.defaults.set(all, forKey: SettingsKey.playlistSort)
    }
}
#endif

