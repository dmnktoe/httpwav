#if os(watchOS)
import Foundation
import Observation
import WatchLink

@Observable
final class WatchSongs {
    private(set) var shelf = WatchShelf()

    @ObservationIgnored private let link: WatchSessionLink
    @ObservationIgnored private let folder: WatchSongFolder
    @ObservationIgnored private var serverID: String?
    @ObservationIgnored private var hasOutdatedRequest = false
    @ObservationIgnored private var receivedSinceRequest = 0
    @ObservationIgnored private var lastUpdate: ContinuousClock.Instant?

    init(link: WatchSessionLink, folder: WatchSongFolder) {
        self.link = link
        self.folder = folder
    }

    var canKeep: Bool { serverID != nil }

    func open(_ account: WatchAccount?) {
        if let known = account?.knownServerIDs { folder.removeServers(except: known) }
        guard account?.serverID != serverID else { return }
        serverID = account?.serverID
        lastUpdate = nil
        guard let serverID else {
            shelf = WatchShelf()
            return
        }
        shelf = folder.shelf(serverID: serverID)
        folder.remove(shelf.dropUnused(), serverID: serverID)
        request()
    }

    func keep(_ list: WatchTrackList) {
        shelf.keep(list)
        saveAndRequest()
    }

    func remove(_ collection: WatchCollection) {
        shelf.remove(collection)
        saveAndRequest()
    }

    func receive(_ delivery: WatchSongDelivery, bytes: Int) {
        guard let serverID, delivery.serverID == serverID else { return }
        shelf.store(delivery.trackID, bytes: bytes)
        folder.remove(shelf.dropUnused(), serverID: serverID)
        receivedSinceRequest += 1
        if receivedSinceRequest >= Self.requestInterval, !shelf.missing.isEmpty { request() }
    }

    func update() async {
        request()
        let now = ContinuousClock.now
        if let lastUpdate, now - lastUpdate < Self.updateInterval { return }
        lastUpdate = now
        let openedServerID = serverID
        for list in shelf.lists {
            guard case .tracks(let new) = await link.send(.tracks(list.collection)) else { continue }
            guard serverID == openedServerID else { return }
            guard !new.tracks.isEmpty, new != list, shelf.list(for: list.collection) != nil else { continue }
            keep(new)
        }
    }

    private func saveAndRequest() {
        guard let serverID else { return }
        folder.remove(shelf.dropUnused(), serverID: serverID)
        try? folder.save(shelf.lists, serverID: serverID)
        hasOutdatedRequest = true
        request()
    }

    private func request() {
        let missing = Array(shelf.missing.prefix(Self.requestLimit))
        guard let serverID, hasOutdatedRequest || !missing.isEmpty else { return }
        receivedSinceRequest = 0
        Task {
            guard case .accepted = await link.send(.songs(serverID: serverID, trackIDs: missing)) else { return }
            hasOutdatedRequest = false
        }
    }

    private static let requestInterval = 5
    private static let requestLimit = 1000
    private static let updateInterval: Duration = .seconds(900)
}
#endif
