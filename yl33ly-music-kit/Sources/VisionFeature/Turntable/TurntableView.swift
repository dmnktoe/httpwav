#if os(visionOS)
import RealityKit
import SwiftUI
import Tokens
import yl33lyMusicCore

struct TurntableView: View {
    @Environment(AppModel.self) private var app
    @Environment(VisionModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: TurntableStage?
    @State private var updates: EventSubscription?

    var body: some View {
        RealityView { [app] content in
            let stage = TurntableStage(grooves: await VinylDisc.grooves())
            content.add(stage.root)
            updates = content.subscribe(to: SceneEvents.Update.self) { event in
                stage.advance(by: event.deltaTime, playing: Self.playing(app.session?.playback))
            }
            self.stage = stage
        } update: { _ in
            stage?.isMotionReduced = reduceMotion
            stage?.show(model.artwork)
        }
        .gesture(armDrag)
        .simultaneousGesture(recordTap)
        .volumeBaseplateVisibility(.hidden)
        .background {
            SceneIdentifierReader { model.turntableSceneID = $0 }
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
        }
        .onDisappear { model.turntableSceneID = nil }
        .followsArtwork(of: app.session)
        .ornament(attachmentAnchor: .scene(.bottomFront)) {
            if let session = app.session {
                TurntableConsole(session: session)
            }
        }
    }

    private var recordTap: some Gesture {
        TapGesture()
            .targetedToAnyEntity()
            .onEnded { value in
                guard stage?.part(of: value.entity) == .record else { return }
                app.session?.playback.togglePlayPause()
            }
    }

    private var armDrag: some Gesture {
        DragGesture()
            .targetedToAnyEntity()
            .onChanged { value in
                guard let stage, app.session?.playback.track != nil, stage.part(of: value.entity) == .tonearm else { return }
                stage.drag(toward: value.convert(value.location3D, from: .local, to: stage.deck))
            }
            .onEnded { _ in
                guard let playback = app.session?.playback, let placement = stage?.drop() else { return }
                switch placement {
                case .rest:
                    playback.pause()
                case .groove(let progress):
                    playback.seek(to: Double(progress) * playback.duration)
                    if !playback.isPlaying { playback.togglePlayPause() }
                }
            }
    }

    private static func playing(_ playback: Playback?) -> TurntableStage.Playing {
        guard let playback, playback.track != nil else {
            return TurntableStage.Playing(hasTrack: false, isRunning: false, progress: 0, levels: [])
        }
        let isRunning = playback.isPositionRunning
        return TurntableStage.Playing(
            hasTrack: true, isRunning: isRunning,
            progress: Float(playback.position(at: Date()) / max(playback.duration, 1)),
            levels: isRunning ? playback.spectrum.levels() ?? [] : []
        )
    }
}

private struct TurntableConsole: View {
    let session: AppModel.Session

    var body: some View {
        VStack(spacing: Spacing.m) {
            NowPlayingTitle(playback: session.playback, alignment: .center)
            PlaybackScrubber(playback: session.playback)
            HStack(spacing: Spacing.l) {
                FavoriteButton(session: session)
                TransportButtons(playback: session.playback)
                RecordRoomButton()
                    .labelStyle(.iconOnly)
            }
        }
        .buttonStyle(.borderless)
        .padding(Spacing.xl)
        .frame(width: Self.width)
        .glassBackgroundEffect()
    }

    private static let width: CGFloat = 440
}
#endif
