#if os(iOS)
import Foundation
import LibraryStore
import httpwavCore
import NowPlayingShare
import SwiftData

enum WidgetCommands {
    static func install(app: AppModel) {
        ShortcutLibrary.app = app
        PlaybackRemote.handler = { [weak app] command in
            guard let app else { return }
            await run(command, app: app)
        }
    }

    static func run(_ command: PlaybackRemoteCommand, app: AppModel) async {
        NowPlayingWidgetPublisher.shared.start(app: app)
        await app.start()
        guard let session = await loadedSession(app) else { return }
        let playback = session.playback
        let radio = session.radio
        if radio.isActive, handle(command, radio: radio) { return }
        switch command {
        case .resume where playback.isPlaying:
            break
        case .togglePlayPause, .resume:
            if playback.track == nil { await waitForRestoredQueue(playback) }
            let recent = playback.track == nil
                ? BuiltInSmartListRules.recentlyPlayed(in: session.content.tracks, since: session.content.historyStart)
                : []
            if recent.isEmpty {
                playback.togglePlayPause()
            } else {
                playback.play(trackIDs: recent)
            }
        case .next:
            if playback.track == nil { await waitForRestoredQueue(playback) }
            playback.next()
        case .playAlbum(let albumID):
            playback.play(trackIDs: playback.albumTrackIDs(albumID))
        case .playSong(let songID):
            let ranked = BuiltInSmartListRules.mostPlayed(in: session.content.tracks)
            if let index = ranked.firstIndex(of: songID) {
                playback.play(trackIDs: ranked, startAt: index)
            } else {
                playback.play(trackIDs: [songID])
            }
        case .playMix(let playlistID):
            let trackIDs = trackIDs(ofPlaylist: playlistID, session: session)
            if !trackIDs.isEmpty { playback.playInOrder(trackIDs) }
        case .playCurrentMix:
            if let mix = MixShelf.featured(ShortcutLibrary.playlists(in: session)) {
                await run(.playMix(mix.id), app: app)
            }
        case .shuffleFavorites:
            let favorites = BuiltInSmartListRules.favorites(in: session.content.tracks)
            if !favorites.isEmpty { playback.playShuffled(favorites) }
        case .continueListening(let albumID):
            if playback.track == nil { await waitForRestoredQueue(playback) }
            playback.continueListening(to: albumID)
        }
    }

    private static func trackIDs(ofPlaylist id: String, session: AppModel.Session) -> [String] {
        var trackIDs = session.playlists.tracks(of: id)
        if trackIDs.isEmpty {
            let stored = FetchDescriptor<LibraryPlaylist>(predicate: #Predicate { $0.id == id })
            trackIDs = (try? session.library.container.mainContext.fetch(stored))?.first?.trackIDs ?? []
        }
        return session.content.rows(for: trackIDs).map(\.id)
    }

    private static func handle(_ command: PlaybackRemoteCommand, radio: RadioPlayer) -> Bool {
        switch command {
        case .togglePlayPause: radio.togglePlayPause()
        case .resume: if !radio.isPlaying { radio.togglePlayPause() }
        case .next: radio.playAdjacentStation(by: 1)
        case .playAlbum, .playSong, .playMix, .playCurrentMix, .shuffleFavorites, .continueListening: return false
        }
        return true
    }

    static func loadedSession(_ app: AppModel) async -> AppModel.Session? {
        for _ in 0..<attempts {
            if let session = app.session, session.content.isLoaded { return session }
            if app.stage == .needsSetup { return nil }
            try? await Task.sleep(for: interval)
        }
        return nil
    }

    private static func waitForRestoredQueue(_ playback: Playback) async {
        for _ in 0..<attempts / 2 where playback.track == nil {
            try? await Task.sleep(for: interval)
        }
    }

    private static let attempts = 60
    private static let interval: Duration = .milliseconds(100)
}
#endif
