#if os(iOS)
import AudioEngine
import httpwavCore
import OSLog
import SwiftUI
import Telemetry
import UIKit

public struct MobileScene: Scene {
    let app: AppModel

    public init(app: AppModel, updateShortcuts: @escaping () -> Void) {
        self.app = app
        ShortcutLibrary.didChange = updateShortcuts
        app.notices.favoriteHaptic = { adding in
            UIImpactFeedbackGenerator(style: adding ? .medium : .light).impactOccurred()
        }
        WidgetCommands.install(app: app)
        BackgroundDownloads.app = app
        ListeningSuggestions.shared.start(app: app)
        WatchBridge.shared.start(app: app)
        RemoteControl.shared.start(app: app)
        Task { await Telemetry.shared.setEnabled(AppProfile.sharesUsageData) }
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
            MobileRootView()
                .environment(app)
                .displayOptions()
                .noticeWindow(app.notices)
                .task {
                    NowPlayingWidgetPublisher.shared.start(app: app)
                }
        }
        .defaultAppStorage(AppProfile.defaults)
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) { [app] in
            await BackgroundRefresh.run(app: app)
        }
    }
}
#endif

