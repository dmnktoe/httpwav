#if os(tvOS)
import yl33lyMusicCore
import Observation
import SwiftUI

enum TVRoute: Hashable {
    case album(String)
    case artist(String)
    case playlist(String)
    case smartList(SmartList)
}

@Observable
final class Navigator {
    var path: [TVRoute] = []

    func show(_ route: TVRoute) {
        if path.last != route { path.append(route) }
    }
}

@Observable
final class PlayerPresenter {
    var isPresented = false

    func present() {
        isPresented = true
    }
}

struct TabStack<Root: View>: View {
    let session: AppModel.Session
    let smartLists: SmartLists
    let root: Root

    @State private var navigator = Navigator()

    init(session: AppModel.Session, smartLists: SmartLists, @ViewBuilder root: () -> Root) {
        self.session = session
        self.smartLists = smartLists
        self.root = root()
    }

    var body: some View {
        @Bindable var navigator = navigator

        NavigationStack(path: $navigator.path) {
            root.navigationDestination(for: TVRoute.self) { route in
                switch route {
                case .album(let id): AlbumScreen(session: session, albumID: id)
                case .artist(let key): ArtistScreen(session: session, artistKey: key)
                case .playlist(let id): PlaylistScreen(session: session, playlistID: id)
                case .smartList(let list): SmartListScreen(session: session, list: list, smartLists: smartLists)
                }
            }
        }
        .environment(navigator)
    }
}
#endif
