#if os(watchOS)
import Foundation
import NavidromeKit
import NowPlayingShare
import Observation
import Telemetry
import UIKit
import WatchLink
import WatchServer
import WidgetKit

@Observable
public final class WatchModel {
    struct Artwork {
        let id: String
        let image: UIImage
        let tint: WidgetTint?
    }

    private(set) var snapshot: WatchSnapshot?
    private(set) var isReachable = false
    private(set) var artwork: Artwork?
    private(set) var server: WatchServer?
    private(set) var ownAccount: WatchAccount?
    private var serverLibrary: WatchLibrary?
    private var prediction: WatchPlayer?

    @ObservationIgnored let covers: WatchCovers
    @ObservationIgnored let songs: WatchSongs
    @ObservationIgnored let local = WatchLocalPlayer()
    @ObservationIgnored private let link: WatchSessionLink
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let signIns: WatchSignInStore
    @ObservationIgnored private let loader = WatchSongLoader()
    @ObservationIgnored private var signInTask: Task<Void, Never>?
    @ObservationIgnored private var hasCurrentSignIn = false
    @ObservationIgnored private var unreachableSince = ContinuousClock.now
    @ObservationIgnored private var isSendingPlays = false
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var pending = 0
    @ObservationIgnored private var artworkID: String?
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var sharedCover: String?
    @ObservationIgnored private var shared: NowPlayingSnapshot?
    @ObservationIgnored private var hasShared = false

    public init() {
        let folder = WatchSongFolder(root: .applicationSupportDirectory.appending(path: "Songs", directoryHint: .isDirectory))
        let link = WatchSessionLink(songFolder: folder)
        self.link = link
        covers = WatchCovers()
        songs = WatchSongs(link: link, folder: folder)
        defaults = .standard
        signIns = WatchSignInStore(defaults: defaults)
    }

    var player: WatchPlayer { playsOnWatch ? local.player : prediction ?? snapshot?.player ?? .idle }
    var playsOnWatch: Bool {
        local.hasItem && (local.player.isPlaying || !isReachable || snapshot?.player.isPlaying != true)
    }
    var library: WatchLibrary {
        let known = snapshot?.library ?? .empty
        guard isDirect else { return known }
        var library = serverLibrary ?? known
        library.stations = []
        library.smartLists.removeAll { $0.list != .favorites }
        library.mixes = known.mixes
        library.playlists.removeAll { playlist in known.mixes.contains { $0.id == playlist.id } }
        return library
    }
    var account: WatchAccount? { snapshot?.account ?? ownAccount }
    var followsPhone: Bool { isReachable && !isDirect }
    var isConnected: Bool { isReachable || server != nil }
    var isDirect: Bool { server != nil && (snapshot?.account == nil || !isReachable) }
    private var skipsPhone: Bool {
        isDirect && (snapshot?.account == nil || ContinuousClock.now - unreachableSince > Self.phoneGrace)
    }

    // MARK: - Start

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        local.onChange = { [weak self] in self?.localPlayerChanged() }
        local.onPlay = { [weak self] in self?.report(trackID: $0, at: $1) }
        covers.ask = { [weak self] in await self?.ask($0) ?? .failed(.unreachable) }
        songs.ask = { [weak self] in await self?.ask($0) ?? .failed(.unreachable) }
        songs.server = { [weak self] in self?.isDirect == true ? self?.server : nil }
        songs.replacesPhone = { [weak self] in self?.isDirect == true && self?.ownAccount == nil }
        songs.onSong = { [weak self] in self?.receiveSong($0, bytes: $1) }
        if let data = defaults.data(forKey: Self.snapshotKey), let stored = WatchWire.decode(WatchSnapshot.self, from: data) {
            snapshot = stored
            updateArtwork()
            updateTelemetry()
        }
        if let entry = signIns.load() { use(entry) }
        songs.open(account)
        PlaybackRemote.handler = { [weak self] command in
            await self?.run(command)
        }
        link.activate(
            onSnapshot: { [weak self] in self?.accept($0) },
            onReachability: { [weak self] in self?.setReachable($0) },
            onSong: { [weak self] in self?.receiveSong($0, bytes: $1) }
        )
    }

    private func receiveSong(_ delivery: WatchSongDelivery, bytes: Int) {
        songs.receive(delivery, bytes: bytes)
        guard let cover = songs.cover(of: delivery.trackID) else { return }
        Task { _ = await covers.cover(id: cover, pixels: WatchWire.artworkPixels) }
    }

    private func setReachable(_ isReachable: Bool) {
        guard isReachable != self.isReachable else { return }
        self.isReachable = isReachable
        if !isReachable { unreachableSince = .now }
        if local.hasItem { localPlayerChanged() }
        guard isReachable else { return }
        hasCurrentSignIn = false
        updateSignIn()
        if artwork == nil {
            artworkID = nil
            updateArtwork()
        }
        Task {
            await refresh()
            await songs.update()
        }
    }

    // MARK: - Requests

    func refresh() async {
        unreachableSince = .now
        if await perform(.refresh) { return }
        await refreshFromServer()
    }

    private func refreshFromServer() async {
        guard isDirect, let server, let new = try? await server.library(), self.server?.serverID == server.serverID else { return }
        serverLibrary = new
        defaults.set(WatchWire.encode(new), forKey: Self.libraryKey)
        await sendPlays()
        await songs.update()
    }

    private func ask(_ request: WatchRequest) async -> WatchReply {
        if !skipsPhone {
            let reply = await link.send(request)
            guard case .failed(.unreachable) = reply else { return reply }
        }
        guard let server else { return .failed(.unreachable) }
        do {
            switch request {
            case .tracks(let collection):
                guard var list = try await server.tracks(of: collection) else { return .failed(.notFound) }
                if case .smartList(let smartList) = collection { list.title = WatchCopy.title(smartList) }
                return .tracks(list)
            case .cover(let id, let pixels):
                return try await server.cover(id: id, pixels: pixels).map(WatchReply.cover) ?? .failed(.notFound)
            case .setFavorite(let trackID, let isStarred):
                try await server.setFavorite(isStarred, trackID: trackID)
                return .accepted
            default:
                return .failed(.unreachable)
            }
        } catch {
            return .failed(.unreachable)
        }
    }

    @discardableResult
    func perform(_ request: WatchRequest) async -> Bool {
        if playsOnWatch, request.isTransport {
            local.perform(request)
            return true
        }
        if request.changesPlayback {
            prediction = player.predicting(request, at: Date())
        }
        pending += 1
        let reply = await ask(request)
        pending -= 1
        if pending == 0 { prediction = nil }
        if case .accepted = reply {
            local.perform(request)
            if case .setFavorite = request, var known = snapshot {
                known.player = known.player.predicting(request, at: Date())
                snapshot = known
                store(known)
            }
            return true
        }
        guard case .snapshot(let new) = reply else {
            if request.changesPlayback { WatchHaptics.failure() }
            return false
        }
        accept(new)
        switch request {
        case .play, .playStation: local.stop()
        case .setFavorite: local.perform(request)
        default: break
        }
        return true
    }

    func play(
        _ collection: WatchCollection, shown: WatchTrackList? = nil, startAt index: Int?, shuffled: Bool, onWatch: Bool
    ) async -> Bool {
        let isKept = songs.shelf.list(for: collection) != nil
        var playsHere = isKept && onWatch
        if !onWatch, isKept || server != nil {
            playsHere = skipsPhone
            if !playsHere { playsHere = await !WatchSessionLink.waitUntilReachable() }
        }
        guard playsHere else {
            return await perform(.play(collection, startAt: index, shuffled: shuffled))
        }
        if playsOnWatch, local.collection == collection, index == nil, !shuffled {
            local.perform(.togglePlayPause)
            return true
        }
        let loads = !onWatch && server != nil
        guard let order = await order(of: collection, shown: shown, startAt: index, shuffled: shuffled, loads: loads) else {
            WatchHaptics.failure()
            return false
        }
        let pausesPhone = isReachable && snapshot?.player.isPlaying == true
        local.play(
            collection, order: order,
            stored: { [songs, loader] in songs.stored($0) ?? loader.stored($0) },
            load: { [loader] in loads ? await loader.load($0) : nil }
        )
        if pausesPhone, case .snapshot(let new) = await link.send(.togglePlayPause) { accept(new) }
        return true
    }

    private func order(
        of collection: WatchCollection, shown: WatchTrackList?, startAt index: Int?, shuffled: Bool, loads: Bool
    ) async -> WatchPlayOrder? {
        var list = shown ?? songs.shelf.list(for: collection)
        if list == nil, loads { list = await tracks(of: collection) }
        guard let list else { return nil }
        var generator = SystemRandomNumberGenerator()
        guard loads else { return songs.shelf.order(of: list, startAt: index, isShuffled: shuffled, using: &generator) }
        return WatchPlayOrder(tracks: list.tracks, startAt: index, isShuffled: shuffled, using: &generator)
    }

    func receivePending() async {
        await link.drain()
    }

    func tracks(of collection: WatchCollection) async -> WatchTrackList? {
        guard case .tracks(let list) = await ask(.tracks(collection)) else { return nil }
        return list
    }

    func queue() async -> WatchQueue? {
        if playsOnWatch { return local.queue }
        guard case .queue(let queue) = await link.send(.queue) else { return nil }
        return queue
    }

    private func run(_ command: PlaybackRemoteCommand) async {
        switch command {
        case .togglePlayPause: await perform(.togglePlayPause)
        case .next: await perform(.next)
        case .playAlbum(let id): _ = await play(.album(id), startAt: nil, shuffled: false, onWatch: false)
        case .resume, .playSong, .playMix, .playCurrentMix, .shuffleFavorites, .continueListening: break
        }
    }

    // MARK: - Sign-in

    nonisolated enum SignInError: LocalizedError {
        case invalidAddress

        var errorDescription: String? {
            String(localized: "This isn’t a valid server address.", bundle: .module)
        }
    }

    func signIn(address: String, username: String, password: String) async throws {
        guard let baseURL = ServerConfiguration.normalizedBaseURL(from: address) else { throw SignInError.invalidAddress }
        let username = username.trimmingCharacters(in: .whitespaces)
        let signIn = WatchSignIn(baseURL: baseURL, username: username, password: password, name: baseURL.host() ?? username)
        try await WatchServer(signIn: signIn).check()
        guard snapshot?.account == nil else { return }
        let entry = WatchSignInStore.Entry(signIn: signIn, isOwn: true)
        try signIns.save(entry)
        local.stop()
        use(entry)
        songs.open(account)
        await refreshFromServer()
    }

    func signOut() {
        guard ownAccount != nil else { return }
        local.stop()
        removeSignIn()
        songs.open(account)
        songs.removeAll()
    }

    private func use(_ entry: WatchSignInStore.Entry) {
        let server = WatchServer(signIn: entry.signIn)
        if let serverID = account?.serverID, snapshot?.account != nil, serverID != server.serverID {
            removeSignIn()
            return
        }
        ownAccount = entry.isOwn ? entry.signIn.watchAccount : nil
        self.server = server
        loader.server = server
        serverLibrary = defaults.data(forKey: Self.libraryKey).flatMap { WatchWire.decode(WatchLibrary.self, from: $0) }
    }

    private func removeSignIn() {
        signIns.remove()
        ownAccount = nil
        server = nil
        loader.server = nil
        serverLibrary = nil
        hasCurrentSignIn = false
        defaults.removeObject(forKey: Self.libraryKey)
        defaults.removeObject(forKey: Self.playsKey)
    }

    private func updateSignIn() {
        guard let serverID = snapshot?.account?.serverID else {
            if server != nil, ownAccount == nil { removeSignIn() }
            return
        }
        if let server, server.serverID != serverID { removeSignIn() }
        guard isReachable, !hasCurrentSignIn, signInTask == nil else { return }
        signInTask = Task {
            defer { signInTask = nil }
            guard case .signIn(let signIn) = await link.send(.signIn), signIn.serverID == serverID,
                  snapshot?.account?.serverID == serverID else { return }
            let entry = WatchSignInStore.Entry(signIn: signIn, isOwn: false)
            guard (try? signIns.save(entry)) != nil else { return }
            hasCurrentSignIn = true
            use(entry)
        }
    }

    // MARK: - Plays

    private func report(trackID: String, at date: Date) {
        guard snapshot?.account == nil, let server else {
            songs.reportPlay(trackID: trackID, at: date)
            return
        }
        unsentPlays.append(WatchPlay(serverID: server.serverID, trackID: trackID, playedAt: date))
        Task { await sendPlays() }
    }

    private var unsentPlays: [WatchPlay] {
        get { defaults.data(forKey: Self.playsKey).flatMap { WatchWire.decode([WatchPlay].self, from: $0) } ?? [] }
        set { defaults.set(WatchWire.encode(newValue), forKey: Self.playsKey) }
    }

    private func sendPlays() async {
        guard !isSendingPlays, let server else { return }
        isSendingPlays = true
        defer { isSendingPlays = false }
        while let play = unsentPlays.first {
            guard play.serverID == server.serverID, (try? await server.report(play)) != nil else { return }
            unsentPlays.removeAll { $0 == play }
        }
    }

    // MARK: - State

    private func accept(_ new: WatchSnapshot) {
        guard new.replaces(snapshot) else { return }
        let serverID = account?.serverID
        snapshot = new
        updateSignIn()
        if account?.serverID != serverID { local.stop() }
        songs.open(account)
        if account == nil, new.isSignedOut == true { songs.removeAll() }
        if pending == 0 { prediction = nil }
        store(new)
        updateArtwork()
        share()
        updateTelemetry()
    }

    private func store(_ snapshot: WatchSnapshot) {
        guard let data = WatchWire.encode(snapshot) else { return }
        defaults.set(data, forKey: Self.snapshotKey)
    }

    private func updateTelemetry() {
        let isEnabled = snapshot?.sharesUsageData ?? false
        Task { await Telemetry.shared.setEnabled(isEnabled) }
    }

    private var settledPlayer: WatchPlayer? { playsOnWatch ? local.player : snapshot?.player }

    private func localPlayerChanged() {
        updateArtwork()
        share()
    }

    private func updateArtwork() {
        let id = settledPlayer?.item?.cover
        guard id != artworkID else { return }
        artworkID = id
        artworkTask?.cancel()
        guard let id else {
            artwork = nil
            sharedCover = nil
            return
        }
        if let cover = covers.cached(id: id, pixels: WatchWire.artworkPixels) {
            show(cover, id: id)
            return
        }
        artworkTask = Task {
            let cover = await covers.cover(id: id, pixels: WatchWire.artworkPixels)
            guard !Task.isCancelled, artworkID == id else { return }
            guard let cover else {
                artwork = nil
                return
            }
            show(cover, id: id)
            share()
        }
    }

    private func show(_ cover: WatchCovers.Cover, id: String) {
        artwork = Artwork(id: id, image: cover.image, tint: cover.tint)
        local.show(cover.image, cover: id)
        let key = NowPlayingShare.coverKey(id: id, size: .thumbnail)
        if !NowPlayingShare.hasCover(key) {
            NowPlayingShare.writeCover(cover.jpeg, key: key)
        }
        NowPlayingShare.pruneCovers(keeping: [key])
        sharedCover = key
    }

    private func share() {
        let player = settledPlayer
        let new = player?.item.map {
            NowPlayingSnapshot(
                trackID: $0.id, albumID: $0.albumID, title: $0.title, artist: $0.subtitle, isPlaying: player?.isPlaying ?? false,
                cover: artwork?.id == $0.cover ? sharedCover : nil, tint: artwork?.id == $0.cover ? artwork?.tint : nil,
                isLive: $0.isLive
            )
        }
        guard !hasShared || new != shared else { return }
        hasShared = true
        shared = new
        NowPlayingShare.write(new)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static let snapshotKey = "watchSnapshot"
    private static let libraryKey = "watchServerLibrary"
    private static let playsKey = "watchUnsentPlays"
    private static let phoneGrace: Duration = .seconds(2)
}
#endif
