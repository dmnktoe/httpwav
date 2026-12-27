#if os(iOS)
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct FavoritesScreen: View {
    typealias Order = FavoritesArrangement.Order

    let session: AppModel.Session

    @AppStorage(SettingsKey.mobileFavoritesOrder) private var storedOrder = Order.dateStarred.rawValue
    @State private var arrangement = FavoritesArrangement()
    @State private var isReady = false
    @State private var filter = TrackFacetFilter()
    @AppStorage(SettingsKey.showsFavoriteFilters, store: AppProfile.defaults) private var showsFilters = true

    private struct Inputs: Equatable {
        var revision: Int
        var order: String
    }

    private var rows: [TrackRow] { arrangement.rows }
    private var shown: [TrackRow] { filter.selection == nil || !showsFilters ? rows : rows.filter { filter.includes($0) } }
    private var offersFilters: Bool { showsFilters && !filter.facets.all.isEmpty }
    private var order: Order { Order(rawValue: storedOrder) ?? .dateStarred }

    var body: some View {
        let shown = shown
        List {
            if !rows.isEmpty {
                Section {
                    hero(shown)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    if offersFilters {
                        TrackFacetBar(filter: filter)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listSectionSeparator(.hidden)
                Section {
                    TrackRows(rows: shown, session: session)
                        .listRowBackground(Color.clear)
                } footer: {
                    ListFooter(tracks: shown)
                }
                .listSectionSeparator(.hidden, edges: .bottom)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .playlistHeroBar(title: SmartList.favorites.title, hasHero: !rows.isEmpty)
        .toolbar {
            if !rows.isEmpty {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    SortMenu(selection: $storedOrder, options: Order.self)
                    KeepOfflineButton(
                        isKept: session.downloads.isKept(smartList: .favorites), trackIDs: rows.map(\.id), downloads: session.downloads
                    ) { kept in
                        session.downloads.setKept(kept, smartList: .favorites)
                    }
                    CollectionMenu(trackIDs: shown.map(\.id), playback: session.playback) {}
                }
            }
        }
        .onAppear {
            guard !isReady, session.content.isLoaded else { return }
            arrangement = FavoritesArrangement.make(session.content.tracks, order: order)
            isReady = true
        }
        .task(id: Inputs(revision: session.content.revision, order: storedOrder)) {
            let arranged = await FavoritesArrangement.arrange(session.content.tracks, order: order)
            guard !Task.isCancelled else { return }
            arrangement = arranged
            isReady = true
            await filter.update(arranged.rows, moodTags: session.moodTags)
        }
        .overlay {
            if !isReady {
                ProgressView()
            } else if rows.isEmpty {
                ContentUnavailableView(
                    SmartList.favorites.title, systemImage: "heart",
                    description: Text(SmartList.favorites.emptyDescription)
                )
                    .symbolDrawing()
            }
        }
    }

    // MARK: Hero

    private func summary(_ shown: [TrackRow]) -> String {
        [
            Formats.count(shown.count, one: String(localized: "song"), many: String(localized: "songs")),
            Formats.totalDuration(seconds: filter.selection == nil || !showsFilters ? arrangement.duration : shown.reduce(0) { $0 + $1.duration })
        ].joined(separator: " · ")
    }

    private func hero(_ shown: [TrackRow]) -> some View {
        PlaylistHero(
            title: SmartList.favorites.title, details: summary(shown), coverIDs: PlaylistArtwork.coverIDs(of: rows),
            trackIDs: shown.map(\.id), session: session,
            bottomInset: offersFilters ? Spacing.s : Spacing.l
        )
        .environment(\.playButtonTint, .neutral)
    }
}
#endif
