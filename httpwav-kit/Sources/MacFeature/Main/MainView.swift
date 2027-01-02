#if os(macOS)
import AppKit
import CoreSpotlight
import LibraryStore
import Onboarding
import httpwavCore
import SwiftData
import SwiftUI
import Tokens

struct RootView: View {
    @Environment(AppModel.self) private var app
    @AppStorage(SettingsKey.syncOnActivate) private var syncOnActivate = true
    @AppStorage(SettingsKey.hasSeenIntroduction) private var hasSeenIntroduction = false
    @AppStorage(SettingsKey.pureBlack) private var pureBlack = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow
    @Environment(\.undoManager) private var undoManager
    @State private var isSettingUp = false
    @State private var requestedItem: AppModel.LibraryItem?

    var body: some View {
        Group {
            switch app.stage {
            case .launching:
                Color.clear
            case .needsSetup:
                Color.clear
            case .ready:
                if let session = app.session {
                    MainView(session: session, requestedItem: $requestedItem)
                        .modelContainer(session.library.container)
                        .id(session.library.location.serverID)
                }
            }
        }
        .frame(minWidth: 960, minHeight: 480)
        .overlay {
            if isSettingUp || app.stage == .needsSetup {
                OnboardingFlow(
                    introduces: !hasSeenIntroduction && app.accounts.isEmpty, isComplete: app.stage == .ready,
                    background: pureBlack && colorScheme == .dark ? .black : Color(nsColor: .windowBackgroundColor),
                    onIntroduced: { hasSeenIntroduction = true }, onFinish: { isSettingUp = false }
                ) { isConnecting in
                    ServerSetupView(isConnecting: isConnecting)
                }
            }
        }
        .onChange(of: app.stage, initial: true) { _, stage in
            switch stage {
            case .launching: break
            case .needsSetup: isSettingUp = true
            case .ready: hasSeenIntroduction = true
            }
        }
        .task {
            let isFirstStart = AppDelegate.model == nil
            AppDelegate.model = app
            SystemNotices.shared.install(on: app)
            RemoteHost.shared.start(app: app)
            await app.start()
            if isFirstStart, AppProfile.defaults.bool(forKey: SettingsKey.miniPlayerOpen) {
                openWindow(id: "mini")
            }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
            Task { requestedItem = await app.openSearchResult(identifier) }
        }
        .whatsNewSheet(stage: app.stage)
        .background(WindowVisibility { isOpen, _ in WindowState.shared.mainIsOpen = isOpen })
        .modifier(PureBlackBackdrop())
        .onChange(of: app.session?.account) { undoManager?.removeAllActions() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if syncOnActivate { app.refreshIfStale() }
        }
    }
}

extension FocusedValues {
    @Entry var focusSearch: (() -> Void)?
}

struct SearchCommands: Commands {
    @FocusedValue(\.focusSearch) private var focusSearch

    var body: some Commands {
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Find") { focusSearch?() }
                .keyboardShortcut("f")
                .disabled(focusSearch == nil)
        }
    }
}

struct MainView: View {
    let session: AppModel.Session
    @Binding var requestedItem: AppModel.LibraryItem?

    @Environment(AppModel.self) private var app

    @State private var search = ""
    @State private var searchScope = SearchScope.all
    @State private var home = HomeArrangement()
    @State private var smartLists = SmartLists()
    @State private var columns = NavigationSplitViewVisibility.all
    @State private var pages = LibraryPageStack()
    @State private var layout = MainWindowLayout()
    @State private var artwork = CoverTint(includesAmbience: true)
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            Sidebar(session: session, smartLists: smartLists)
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 320)
        } detail: {
            LibraryPageHost(pages: pages, session: session, search: search) { detail }
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                    layout.update(detailWidth: $0)
                }
                .background(WindowResizeProbe(layout: layout))
                .environment(\.openLibraryPage, pages.openAction)
                .overlay(alignment: .top) { NoticeBanner(center: app.notices) }
                .safeAreaInset(edge: .top, spacing: 0) {
                    MainWindowToolbar(
                        session: session, smartLists: smartLists, pages: pages, layout: layout,
                        isSearching: isSearchShown, sidebarHidden: columns == .detailOnly, artwork: artwork
                    )
                }
                .ignoresSafeArea(.container, edges: .top)
        }
        .searchable(text: $search, placement: .sidebar, prompt: "Search")
        .searchFocused($searchFocused)
        .focusedSceneValue(\.focusSearch) { searchFocused = true }
        .navigationTitle("httpwav")
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .onChange(of: session.playlists.selection) { leaveSearch() }
        .onChange(of: WindowState.shared.rootRequests) { leaveSearch() }
        .onChange(of: search.isEmpty) { _, isEmpty in
            if isEmpty { searchScope = .all }
        }
        .onChange(of: WindowState.shared.requestedPage, initial: true) { _, page in
            guard let page else { return }
            WindowState.shared.requestedPage = nil
            pages.open(page)
        }
        .task(id: session.content.revision) {
            await smartLists.update(from: session.content)
            await session.smartPlaylists.update()
        }
        .onChange(of: app.notices.pendingAction, initial: true) { _, action in
            let item: SidebarItem
            switch action {
            case .signIn: item = .server
            case .showPlaylist(let id): item = .playlist(id)
            case .retrySync, .retryStation, nil: return
            }
            app.notices.pendingAction = nil
            select(item)
        }
        .onChange(of: requestedItem, initial: true) { _, item in
            switch item {
            case .album(let id): show(.album(id))
            case .artist(let key, _): show(.artist(key))
            case .playlist(let id): select(.playlist(id))
            case nil: return
            }
            requestedItem = nil
        }
    }

    private func show(_ page: LibraryPage) {
        leaveSearch()
        WindowState.shared.requestedPage = page
    }

    private func select(_ item: SidebarItem) {
        leaveSearch()
        if session.playlists.selection == item {
            WindowState.shared.rootRequests += 1
        } else {
            session.playlists.selection = item
        }
    }

    private var isSearchShown: Bool {
        !search.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func leaveSearch() {
        search = ""
    }

    @ViewBuilder
    private var detail: some View {
        if isSearchShown {
            SearchView(query: search, scope: $searchScope, session: session, pages: pages, leave: leaveSearch)
        } else {
            library
        }
    }

    @ViewBuilder
    private var library: some View {
        switch pages.root ?? session.playlists.selection ?? .music {
        case .home:
            HomeView(session: session, smartLists: smartLists, pages: pages, home: home, layout: layout)
        case .music:
            MusicView(session: session)
        case .artists:
            CategoryView(kind: .artists, session: session)
        case .genres:
            CategoryView(kind: .genres, session: session)
        case .albums:
            AlbumsView(session: session)
        case .compilations:
            AlbumsView(session: session, section: .compilations)
        case .smart(.favorites):
            FavoritesView(session: session)
        case .smart(.mostPlayed):
            TopSongsView(session: session, smartLists: smartLists, pages: pages)
        case .smart(let list):
            SmartListView(list: list, lists: smartLists, session: session)
                .id(list)
        case .smartPlaylist(let id):
            SmartListView(smartPlaylist: id, session: session)
                .id(id)
        case .playlists:
            PlaylistsOverview(session: session, smartLists: smartLists, layout: layout)
        case .server:
            ServerSummaryView(session: session)
        case .radio:
            RadioView(session: session)
        case .statistics:
            StatisticsView(session: session, pages: pages)
        case .downloaded:
            DownloadsView(session: session)
        case .playlist:
            EmptyView()
        }
    }
}
#endif
