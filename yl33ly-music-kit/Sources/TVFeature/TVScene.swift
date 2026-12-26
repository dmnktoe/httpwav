#if os(tvOS)
import AudioEngine
import yl33lyMusicCore
import OSLog
import SwiftUI

public struct TVScene: Scene {
    let app: AppModel

    public init(app: AppModel) {
        self.app = app
        PlaybackInterruptions.shared.start { [app] in app.session?.playback }
        do {
            try PlaybackSession.configure()
        } catch {
            Logger(subsystem: AppProfile.bundleID, category: "Playback")
                .error("Audio session couldn't be configured: \(String(describing: error), privacy: .public)")
        }
    }

    public var body: some Scene {
        WindowGroup {
            TVRootView()
                .environment(app)
        }
        .defaultAppStorage(AppProfile.defaults)
    }
}
#endif
