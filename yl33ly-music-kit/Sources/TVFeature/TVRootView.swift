#if os(tvOS)
import yl33lyMusicCore
import SwiftUI

struct TVRootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch app.stage {
            case .launching:
                ProgressView()
            case .needsSetup:
                SignInView(purpose: .firstServer)
            case .ready:
                if let session = app.session {
                    MainTabView(session: session)
                        .modelContainer(session.library.container)
                        .id(session.library.location.serverID)
                }
            }
        }
        .noticeOverlay(app.notices)
        .task { await app.start() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            if app.stage == .launching { Task { await app.start() } }
            app.refreshIfStale()
        }
    }
}
#endif
