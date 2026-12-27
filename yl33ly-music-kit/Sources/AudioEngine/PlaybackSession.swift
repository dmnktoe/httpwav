#if os(iOS) || os(visionOS)
import AVFAudio

public enum PlaybackSession {
    public static func configure() throws {
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio)
    }

    public static func activate() throws {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback {
            try configure()
        }
        try session.setActive(true)
    }

    public static func activate() async throws {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback {
            try configure()
        }
        _ = try await session.activate(options: [])
    }

    public static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
#endif

#if os(visionOS)
public enum SoundStage: Equatable, Sendable {
    case automatic
    case turntable(sceneID: String)
    case room
}

extension PlaybackSession {
    public static func place(_ stage: SoundStage) throws {
        let session = AVAudioSession.sharedInstance()
        switch stage {
        case .automatic:
            try session.setIntendedSpatialExperience(
                .headTracked(soundStageSize: .automatic, anchoringStrategy: .automatic)
            )
        case .turntable(let sceneID):
            try session.setIntendedSpatialExperience(
                .headTracked(soundStageSize: .small, anchoringStrategy: .scene(identifier: sceneID))
            )
        case .room:
            try session.setIntendedSpatialExperience(.headTracked(soundStageSize: .large, anchoringStrategy: .front))
        }
    }
}
#endif

