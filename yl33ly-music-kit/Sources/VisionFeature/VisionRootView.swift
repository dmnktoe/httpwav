#if os(visionOS)
import SwiftUI
import yl33lyMusicCore

struct VisionRootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.syncOnActivate) private var syncOnActivate = true

    var body: some View {
        Group {
            switch app.stage {
            case .launching:
                ProgressView()
            case .needsSetup:
                SignInView()
            case .ready:
                if let session = app.session {
                    LibraryView(session: session)
                        .modelContainer(session.library.container)
                        .id(session.library.location.serverID)
                }
            }
        }
        .noticeOrnament(app.notices)
        .followsArtwork(of: app.session)
        .task { await app.start() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            if app.stage == .launching { Task { await app.start() } }
            if syncOnActivate { app.refreshIfStale() }
        }
    }
}
#endif
