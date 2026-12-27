#if os(visionOS)
import AudioEngine
import OSLog
import SwiftUI
import yl33lyMusicCore

enum VisionSpace {
    static let library = "library"
    static let turntable = "turntable"
    static let room = "room"
}

public struct VisionScene: Scene {
    let app: AppModel
    let model: VisionModel

    @State private var immersion: any ImmersionStyle = .mixed

    public init(app: AppModel, model: VisionModel) {
        self.app = app
        self.model = model
        PlaybackInterruptions.shared.start { [app] in app.session?.playback }
        do {
            try PlaybackSession.configure()
        } catch {
            Logger(subsystem: AppProfile.bundleID, category: "Playback")
                .error("Audio session couldn't be configured: \(String(describing: error), privacy: .public)")
        }
    }

    public var body: some Scene {
        WindowGroup(id: VisionSpace.library) {
            VisionRootView()
                .environment(app)
                .environment(model)
        }
        .defaultSize(width: 1180, height: 760)
        .defaultAppStorage(AppProfile.defaults)

        Window("Turntable", id: VisionSpace.turntable) {
            TurntableView()
                .environment(app)
                .environment(model)
        }
        .windowStyle(.volumetric)
        .defaultSize(width: 0.56, height: 0.42, depth: 0.5, in: .meters)
        .volumeWorldAlignment(.gravityAligned)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        ImmersiveSpace(id: VisionSpace.room) {
            RecordRoomView()
                .environment(app)
                .environment(model)
        }
        .immersionStyle(selection: $immersion, in: .mixed)
    }
}
#endif
