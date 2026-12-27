#if os(visionOS)
import Combine
import LibraryStore
import RealityKit
import SwiftUI
import yl33lyMusicCore

struct RecordRoomView: View {
    @Environment(AppModel.self) private var app
    @Environment(VisionModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage: RoomStage?
    @State private var subscriptions: [EventSubscription] = []
    @State private var crate = AlbumCrate.recentlyAdded

    private nonisolated enum Panel {
        case console
        case lyrics
    }

    private struct CrateInputs: Equatable {
        var serverID: String?
        var crate: AlbumCrate
        var hasAlbums: Bool
        var isStageReady: Bool
    }

    var body: some View {
        RealityView { [app] content, attachments in
            let stage = RoomStage(grooves: await VinylDisc.grooves())
            content.add(stage.root)
            if let console = attachments.entity(for: Panel.console) {
                console.position = [0, 0.78, -1.1]
                console.orientation = simd_quatf(angle: -25 * .pi / 180, axis: [1, 0, 0])
                stage.root.addChild(console)
            }
            if let lyrics = attachments.entity(for: Panel.lyrics) {
                lyrics.position = [0, 1.02, -1.7]
                stage.root.addChild(lyrics)
            }
            subscriptions = [
                content.subscribe(to: SceneEvents.Update.self) { event in
                    let playback = app.session?.playback
                    let isRunning = playback?.isPositionRunning ?? false
                    stage.advance(
                        by: event.deltaTime, isRunning: isRunning, levels: isRunning ? playback?.spectrum.levels() ?? [] : []
                    )
                },
                content.subscribe(to: AccessibilityEvents.Activate.self) { event in
                    Self.select(event.entity, on: stage, in: app.session)
                },
            ]
            stage.lightsSurroundings = Self.isCool
            self.stage = stage
        } update: { _, _ in
            stage?.isMotionReduced = reduceMotion
            stage?.show(model.artwork)
        } attachments: {
            Attachment(id: Panel.console) {
                if let session = app.session {
                    RoomConsole(session: session) { crate = crate.reshuffled }
                }
            }
            Attachment(id: Panel.lyrics) {
                if let session = app.session {
                    LyricsRibbon(session: session)
                }
            }
        }
        .gesture(
            TapGesture()
                .targetedToAnyEntity()
                .onEnded { value in
                    guard let stage else { return }
                    Self.select(value.entity, on: stage, in: app.session)
                }
        )
        .preferredSurroundingsEffect(.colorMultiply(model.tint.mix(with: .gray, by: Self.surroundingsGray)))
        .followsArtwork(of: app.session)
        .task(id: crateInputs) { await fillWall() }
        .onReceive(Self.thermalChanges) { _ in stage?.lightsSurroundings = Self.isCool }
        .onAppear { model.isRoomOpen = true }
        .onDisappear { model.isRoomOpen = false }
    }

    private var crateInputs: CrateInputs {
        CrateInputs(
            serverID: app.session?.library.location.serverID, crate: crate,
            hasAlbums: app.session?.content.albums.isEmpty == false, isStageReady: stage != nil
        )
    }

    private func fillWall() async {
        guard let stage, let session = app.session else { return }
        let albums = await crate.pick(CoverWallLayout.standard.capacity, from: session.content.albums)
        guard !Task.isCancelled else { return }
        await stage.hang(albums, covers: session.covers)
    }

    private static func select(_ entity: Entity, on stage: RoomStage, in session: AppModel.Session?) {
        guard let playback = session?.playback, let target = stage.target(of: entity) else { return }
        switch target {
        case .sleeve:
            playback.togglePlayPause()
        case .album(let id):
            playback.setShuffled(false)
            playback.play(trackIDs: playback.albumTrackIDs(id), startAt: 0)
        }
    }

    private static var isCool: Bool {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal, .fair: true
        default: false
        }
    }

    private static let thermalChanges = NotificationCenter.default
        .publisher(for: ProcessInfo.thermalStateDidChangeNotification)
        .receive(on: DispatchQueue.main)
    private static let surroundingsGray = 0.55
}
#endif
