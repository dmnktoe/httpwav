#if os(iOS)
import Foundation
import Intents
import LibraryStore
import Observation
import OSLog
import httpwavCore

final class ListeningSuggestions {
    static let shared = ListeningSuggestions()

    private nonisolated static let log = Logger(subsystem: AppProfile.bundleID, category: "Suggestions")

    private weak var app: AppModel?
    private var serverIDs = Set<String>()
    private var donated: SpotlightLink?
    private var donationTask: Task<Void, Never>?

    func start(app: AppModel) {
        guard self.app == nil, AppProfile.demoTrackCount == nil else { return }
        self.app = app
        observe()
    }

    private func observe() {
        guard let app else { return }
        let (link, current) = withObservationTracking {
            (Self.playingAlbum(in: app.session), Set(app.accounts.map(\.location.serverID)))
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
        for serverID in serverIDs.subtracting(current) { forget(serverID) }
        serverIDs = current
        guard let link, link != donated, let session = app.session else { return }
        donated = link
        donationTask?.cancel()
        donationTask = Task { await donate(link, in: session) }
    }

    private static func playingAlbum(in session: AppModel.Session?) -> SpotlightLink? {
        guard let session, let albumID = session.playback.resumeAlbumID, session.playback.isPlaying(albumID: albumID) else { return nil }
        return SpotlightLink(serverID: session.library.location.serverID, kind: .album, itemID: albumID)
    }

    private func donate(_ link: SpotlightLink, in session: AppModel.Session) async {
        guard let album = session.content.albums.first(where: { $0.id == link.itemID }) else { return }
        var cover: Data?
        if let id = album.coverArt { cover = try? await session.covers.data(id: id, size: .grid) }
        guard !Task.isCancelled, serverIDs.contains(link.serverID) else { return }

        let item = INMediaItem(
            identifier: link.identifier, title: album.name.isEmpty ? String(localized: "Unknown Album") : album.name,
            type: .album, artwork: cover.map { INImage(imageData: $0) }, artist: album.artist
        )
        let intent = INPlayMediaIntent(
            mediaItems: nil, mediaContainer: item, playShuffled: false, playbackRepeatMode: .none, resumePlayback: true,
            playbackQueueLocation: .unknown, playbackSpeed: nil, mediaSearch: nil
        )
        let interaction = INInteraction(intent: intent, response: nil)
        interaction.groupIdentifier = link.serverID
        interaction.donate { @Sendable error in
            guard let error else { return }
            Self.log.error("Album not suggested to the system: \(String(describing: error), privacy: .private)")
        }
    }

    private func forget(_ serverID: String) {
        if donated?.serverID == serverID { donated = nil }
        INInteraction.delete(with: serverID) { @Sendable error in
            guard let error else { return }
            Self.log.error("Suggestions not removed: \(String(describing: error), privacy: .private)")
        }
    }

    // MARK: - Playing a Suggestion

    static func play(_ identifier: String?) async -> Bool {
        guard let link = identifier.flatMap(SpotlightLink.init), link.kind == .album, let app = ShortcutLibrary.app else { return false }
        await app.start()
        guard let account = app.accounts.first(where: { $0.location.serverID == link.serverID }) else { return false }
        await app.switchTo(account)
        guard let session = try? await ShortcutLibrary.session(), session.account == account,
              !session.playback.albumTrackIDs(link.itemID).isEmpty else { return false }
        if !session.playback.isPlaying(albumID: link.itemID) {
            await WidgetCommands.run(.continueListening(link.itemID), app: app)
        }
        return true
    }
}

nonisolated final class PlayMediaHandler: NSObject, INPlayMediaIntentHandling {
    private struct Reply: @unchecked Sendable {
        let send: (INPlayMediaIntentResponse) -> Void
    }

    func handle(intent: INPlayMediaIntent, completion: @escaping (INPlayMediaIntentResponse) -> Void) {
        let identifier = intent.mediaContainer?.identifier ?? intent.mediaItems?.first?.identifier
        let reply = Reply(send: completion)
        Task { @MainActor in
            let didPlay = await ListeningSuggestions.play(identifier)
            reply.send(INPlayMediaIntentResponse(code: didPlay ? .success : .failure, userActivity: nil))
        }
    }
}
#endif
