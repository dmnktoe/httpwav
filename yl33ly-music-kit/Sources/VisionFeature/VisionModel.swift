#if os(visionOS)
import AudioEngine
import DesignSystem
import LibraryStore
import Observation
import OSLog
import RealityKit
import SwiftUI
import UIKit
import yl33lyMusicCore

@Observable
public final class VisionModel {
    struct Artwork {
        let coverID: String
        let texture: TextureResource
        let tint: Color

        var lightColor: UIColor { UIColor(tint) }
    }

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "Vision")

    private(set) var artwork: Artwork?
    var isRoomOpen = false {
        didSet { placeSound() }
    }
    var turntableSceneID: String? {
        didSet { placeSound() }
    }

    @ObservationIgnored private var soundStage = SoundStage.automatic

    public init() {}

    var tint: Color { artwork?.tint ?? Self.neutralTint }

    func showArtwork(_ coverID: String?, from covers: CoverArtCache) async {
        guard let coverID else {
            artwork = nil
            return
        }
        guard artwork?.coverID != coverID else { return }
        guard let image = try? await covers.image(id: coverID, size: .large),
              let texture = try? await TextureResource(image: image, options: .init(semantic: .color)) else {
            if !Task.isCancelled { artwork = nil }
            return
        }
        let accent = await CoverAccent.extract(from: image)
        guard !Task.isCancelled else { return }
        let tint = if case .color(_, let wash) = accent { wash } else { Self.neutralTint }
        artwork = Artwork(coverID: coverID, texture: texture, tint: tint)
    }

    private func placeSound() {
        let stage: SoundStage = if isRoomOpen {
            .room
        } else if let turntableSceneID {
            .turntable(sceneID: turntableSceneID)
        } else {
            .automatic
        }
        guard stage != soundStage else { return }
        do {
            try PlaybackSession.place(stage)
            soundStage = stage
        } catch {
            Self.log.error("Sound stage not placed: \(String(describing: error), privacy: .public)")
        }
    }

    private static let neutralTint = Color(white: 0.75)
}

private struct ArtworkFollower: ViewModifier {
    let session: AppModel.Session?

    @Environment(VisionModel.self) private var model

    private struct Inputs: Equatable {
        var serverID: String?
        var coverID: String?
    }

    func body(content: Content) -> some View {
        content.task(id: Inputs(serverID: session?.library.location.serverID, coverID: session?.playback.coverID)) {
            guard let session else { return }
            await model.showArtwork(session.playback.coverID, from: session.covers)
        }
    }
}

extension View {
    func followsArtwork(of session: AppModel.Session?) -> some View {
        modifier(ArtworkFollower(session: session))
    }
}
#endif
