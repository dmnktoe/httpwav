#if os(iOS)
import CoreGraphics
import DesignSystem
import Foundation
import LibraryStore
import NavidromeKit
import httpwavCore
import NowPlayingShare
import Observation
import OSLog
import UIKit
import WidgetKit

final class NowPlayingWidgetPublisher {
    static let shared = NowPlayingWidgetPublisher()

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "Widgets")

    private struct Artwork: Equatable {
        var coverArt: String
        var artwork: String?
        var thumbnail: String?
        var tint: WidgetTint?
    }

    private struct Station {
        var id: String
        var name: String
        var streamTitle: String?
        var isPlaying: Bool
        var image: CGImage?
    }

    private enum ArtworkSource {
        case cover(String)
        case station(String, CGImage?)

        var id: String {
            switch self {
            case .cover(let id): id
            case .station(let id, _): "station-\(id)"
            }
        }
    }

    private struct ShelfInputs: Equatable {
        var revision: Int
        var resumeAlbumID: String?
        var playlists: [PlaylistsModel.Summary]
    }

    private struct Observed {
        var track: TrackRow?
        var station: Station?
        var isPlaying: Bool
        var covers: CoverArtCache?
        var content: LibraryContent?
        var shelfInputs: ShelfInputs?
        var isSignedOut: Bool

        var artworkSource: ArtworkSource? {
            if let station { return .station(station.id, station.image) }
            return track?.coverArt.map { .cover($0) }
        }
    }

    private weak var app: AppModel?
    private var isStarted = false
    private var hasPublished = false
    private var shown: NowPlayingSnapshot?
    private var artwork: Artwork?
    private var artworkTask: Task<Void, Never>?
    private var requested: String?
    private var tints: [String: WidgetTint] = [:]
    private var shelf: WidgetShelf?
    private var shelfInputs: ShelfInputs?
    private var shelfTask: Task<Void, Never>?
    private var shelfBuilds = 0
    private var observed: Observed?
    private var terminationObserver: (any NSObjectProtocol)?
    private var activationObserver: (any NSObjectProtocol)?
    private var weekTask: Task<Void, Never>?
    private var weekTrackID: String?
    private var weekDate: Date?

    func start(app: AppModel) {
        guard !isStarted else { return }
        isStarted = true
        self.app = app
        if !NowPlayingShare.isAvailable {
            Self.log.error("The app group container is missing; widgets get no data. Sign the app with its entitlements.")
        }
        terminationObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.publishStopped() }
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleWeek() }
        }
        observe()
    }

    private func observe() {
        guard let app else { return }
        let observed = withObservationTracking {
            let session = app.session
            let playback = session?.playback
            let radio = session?.radio
            let station = radio?.station.map {
                Station(
                    id: $0.id, name: $0.name, streamTitle: radio?.streamTitle, isPlaying: radio?.isPlaying ?? false,
                    image: radio?.stationImage
                )
            }
            return Observed(
                track: playback?.track,
                station: station,
                isPlaying: playback?.isPlaying ?? false,
                covers: session?.covers,
                content: session?.content,
                shelfInputs: session.flatMap {
                    guard $0.content.isLoaded else { return nil }
                    return ShelfInputs(
                        revision: $0.content.revision, resumeAlbumID: $0.playback.resumeAlbumID, playlists: $0.playlists.all
                    )
                },
                isSignedOut: app.stage == .needsSetup && app.accounts.isEmpty
            )
        } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.observe() }
        }
        self.observed = observed
        updateArtwork(from: observed.artworkSource, covers: observed.covers)
        publishNowPlaying()
        if observed.shelfInputs != shelfInputs {
            shelfInputs = observed.shelfInputs
            scheduleShelf(content: observed.content, covers: observed.covers)
            scheduleWeek()
        }
        if observed.track?.id != weekTrackID {
            weekTrackID = observed.track?.id
            scheduleWeek()
        }
        if observed.isSignedOut { removeLibrary() }
    }

    // MARK: - Now Playing

    private func updateArtwork(from source: ArtworkSource?, covers: CoverArtCache?) {
        guard let source else {
            artworkTask?.cancel()
            requested = nil
            artwork = nil
            return
        }
        let id = source.id
        if artwork?.coverArt == id, artwork?.artwork != nil || requested == id { return }
        let artworkKey = NowPlayingShare.coverKey(id: id, size: .artwork)
        let thumbnailKey = NowPlayingShare.coverKey(id: id, size: .thumbnail)
        if let tint = tints[id], NowPlayingShare.hasCover(artworkKey), NowPlayingShare.hasCover(thumbnailKey) {
            artworkTask?.cancel()
            requested = nil
            artwork = Artwork(coverArt: id, artwork: artworkKey, thumbnail: thumbnailKey, tint: tint)
            return
        }
        let load: (() async -> WidgetArtwork.Rendered?)?
        switch source {
        case .cover(let coverArt):
            load = covers.map { covers in
                {
                    guard let data = try? await covers.data(id: coverArt, size: .grid) else { return nil }
                    return await WidgetArtwork.render(data, sizes: WidgetCoverSize.allCases)
                }
            }
        case .station(_, let image):
            load = image.map { image in { await WidgetArtwork.render(image, sizes: WidgetCoverSize.allCases) } }
        }
        guard artwork?.coverArt != id || load != nil else { return }
        artworkTask?.cancel()
        requested = nil
        artwork = Artwork(coverArt: id)
        guard let load else { return }
        requested = id
        artworkTask = Task {
            let rendered = await load()
            guard !Task.isCancelled, requested == id, let rendered else { return }
            requested = nil
            for (size, file) in rendered.files {
                NowPlayingShare.writeCover(file, key: NowPlayingShare.coverKey(id: id, size: size))
            }
            if let tint = rendered.tint { tints[id] = tint }
            artwork = Artwork(
                coverArt: id,
                artwork: rendered.files[.artwork] == nil ? nil : artworkKey,
                thumbnail: rendered.files[.thumbnail] == nil ? nil : thumbnailKey,
                tint: rendered.tint
            )
            publishNowPlaying()
        }
    }

    private func publishNowPlaying() {
        guard let observed else { return }
        let snapshot = nowPlaying(observed)
        guard !hasPublished || snapshot != shown else { return }
        hasPublished = true
        shown = snapshot
        NowPlayingShare.write(snapshot)
        pruneCovers()
        WidgetCenter.shared.reloadTimelines(ofKind: NowPlayingShare.Kind.nowPlaying)
    }

    private func publishStopped() {
        guard var snapshot = shown, snapshot.isPlaying else { return }
        snapshot.isPlaying = false
        shown = snapshot
        NowPlayingShare.write(snapshot)
        WidgetCenter.shared.reloadTimelines(ofKind: NowPlayingShare.Kind.nowPlaying)
    }

    private func nowPlaying(_ observed: Observed) -> NowPlayingSnapshot? {
        if let station = observed.station {
            return NowPlayingSnapshot(
                trackID: ArtworkSource.station(station.id, nil).id, albumID: nil, title: station.name,
                artist: Self.liveSubtitle(station), isPlaying: station.isPlaying,
                cover: artwork?.artwork, tint: artwork?.tint, isLive: true
            )
        }
        return observed.track.map {
            NowPlayingSnapshot(
                trackID: $0.id, albumID: $0.albumID, title: $0.title, artist: $0.artist, isPlaying: observed.isPlaying,
                cover: artwork?.artwork, tint: artwork?.tint
            )
        }
    }

    private static func liveSubtitle(_ station: Station) -> String {
        station.streamTitle ?? String(localized: "Internet Radio")
    }

    // MARK: - Recently and Most Played

    private func scheduleShelf(content: LibraryContent?, covers: CoverArtCache?) {
        shelfTask?.cancel()
        guard let content, let covers else { return }
        let tracks = content.tracks
        let albums = content.albums
        let historyStart = content.historyStart
        let resumePoint = app?.session?.playback.resumePoint
        let playlists = shelfInputs?.playlists ?? []
        shelfTask = Task {
            try? await Task.sleep(for: Self.shelfDelay)
            guard !Task.isCancelled else { return }
            shelfBuilds += 1
            let picked = await Self.pick(tracks: tracks, albums: albums, since: historyStart, resuming: resumePoint)
            var new = await buildShelf(albums: picked.albums, tracks: picked.tracks, covers: covers)
            new.favorites = WidgetFavorites(
                count: picked.favorites.count, latest: picked.favorites.first?.title,
                covers: await wall(of: picked.favorites, covers: covers)
            )
            new.mixes = await buildMixes(from: playlists, content: content, covers: covers)
            shelfBuilds -= 1
            guard !Task.isCancelled else { return }
            let hasChanged = new != shelf
            if hasChanged {
                shelf = new
                NowPlayingShare.write(new)
            }
            pruneCovers()
            if hasChanged { WidgetCenter.shared.reloadAllTimelines() }
        }
    }

    private func removeLibrary() {
        shelfTask?.cancel()
        shelf = nil
        weekDate = nil
        guard NowPlayingShare.readShelf() != nil || NowPlayingShare.readWeek() != nil else { return }
        NowPlayingShare.write(WidgetShelf?.none)
        NowPlayingShare.write(ListeningWeek?.none)
        NowPlayingShare.pruneCovers(keeping: [])
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func buildShelf(albums: [AlbumRow], tracks: [TrackRow], covers: CoverArtCache) async -> WidgetShelf {
        var recentlyPlayed: [WidgetItem] = []
        for album in albums {
            let size: WidgetCoverSize = recentlyPlayed.isEmpty ? .artwork : .thumbnail
            let cover = await thumbnail(for: album.coverArt, size: size, covers: covers)
            recentlyPlayed.append(WidgetItem(id: album.id, title: album.name, subtitle: album.artist, cover: cover))
        }
        var mostPlayed: [WidgetItem] = []
        for track in tracks {
            let cover = await thumbnail(for: track.coverArt, size: .thumbnail, covers: covers)
            mostPlayed.append(WidgetItem(id: track.id, title: track.title, subtitle: track.artist, cover: cover, playCount: track.playCount))
        }
        return WidgetShelf(recentlyPlayed: recentlyPlayed, mostPlayed: mostPlayed)
    }

    private func buildMixes(
        from playlists: [PlaylistsModel.Summary], content: LibraryContent, covers: CoverArtCache
    ) async -> [WidgetMix] {
        if playlists.isEmpty, UIApplication.shared.applicationState == .background {
            return (shelf ?? NowPlayingShare.readShelf())?.mixes ?? []
        }
        var mixes: [WidgetMix] = []
        for hour in MixShelf.slotHours {
            guard let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()),
                  let entry = MixShelf.featured(playlists, at: date), let mix = entry.playlist.mix else { continue }
            let rows = content.rows(for: entry.playlist.trackIDs)
            let tint = mix.tint.vivid
            mixes.append(
                WidgetMix(
                    startHour: hour, id: entry.id, title: entry.title, systemImage: mix.systemImage, count: rows.count,
                    tint: WidgetTint(red: tint.red, green: tint.green, blue: tint.blue),
                    covers: await wall(of: rows, covers: covers)
                )
            )
        }
        return mixes
    }

    private func wall(of tracks: [TrackRow], covers: CoverArtCache) async -> [String] {
        var keys: [String] = []
        for coverArt in PlaylistArtwork.coverIDs(of: tracks, limit: WidgetShelf.coverWall) {
            if let key = await thumbnail(for: coverArt, size: .thumbnail, covers: covers) { keys.append(key) }
        }
        return keys
    }

    private func thumbnail(for coverArt: String?, size: WidgetCoverSize, covers: CoverArtCache) async -> String? {
        guard let coverArt else { return nil }
        let key = NowPlayingShare.coverKey(id: coverArt, size: size)
        if NowPlayingShare.hasCover(key) { return key }
        guard let data = try? await covers.data(id: coverArt, size: .grid), !Task.isCancelled else { return nil }
        let rendered = await WidgetArtwork.render(data, sizes: [size])
        guard let file = rendered.files[size] else { return nil }
        NowPlayingShare.writeCover(file, key: key)
        return key
    }

    @concurrent
    private nonisolated static func pick(
        tracks: [TrackRow], albums: [AlbumRow], since start: Date?, resuming point: ResumePoint?
    ) async -> (albums: [AlbumRow], tracks: [TrackRow], favorites: [TrackRow]) {
        let recent = HomeShelves.latestAlbums(
            tracks: tracks, albums: albums, since: start, resuming: point, limit: WidgetShelf.recentlyPlayedLimit
        )
        let topIDs = BuiltInSmartListRules.mostPlayed(in: tracks).prefix(WidgetShelf.mostPlayedLimit)
        let tracksByID = Dictionary(tracks.filter { topIDs.contains($0.id) }.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let favorites = tracks.filter(\.isStarred).sorted {
            ($0.dateStarred ?? .distantPast, $0.id) > ($1.dateStarred ?? .distantPast, $1.id)
        }
        return (recent, topIDs.compactMap { tracksByID[$0] }, favorites)
    }

    // MARK: - Listening Time

    private func scheduleWeek() {
        guard weekTask == nil, let session = app?.session, session.content.isLoaded else { return }
        weekTask = Task {
            await publishWeek(of: session)
            weekTask = nil
        }
    }

    private func publishWeek(of session: AppModel.Session) async {
        let account = session.library.location.serverID
        let stored = NowPlayingShare.readWeek()
        let isRecent = weekDate.map { Date().timeIntervalSince($0) < Self.weekInterval } ?? false
        if isRecent, stored?.account == account { return }
        guard await Self.showsListeningTime() else { return }
        let week: ListeningWeek?
        do {
            let stats = try await session.listening.week()
            week = ListeningWeek(
                account: account,
                days: stats.timeline.map { ListeningWeek.Day(start: $0.start, seconds: $0.seconds) },
                previousSeconds: stats.previousSeconds, topArtist: stats.artists.first?.name
            )
            weekDate = Date()
        } catch is PlayHistoryError {
            week = nil
        } catch {
            Self.log.error("Listening time not loaded: \(String(describing: error), privacy: .private)")
            week = stored?.account == account ? stored : nil
        }
        guard app?.session?.library.location.serverID == account, week != stored else { return }
        NowPlayingShare.write(week)
        for kind in Self.listeningKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    private nonisolated static func showsListeningTime() async -> Bool {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let widgets = (try? result.get()) ?? []
                continuation.resume(returning: widgets.contains { listeningKinds.contains($0.kind) })
            }
        }
    }

    private nonisolated static let listeningKinds = [NowPlayingShare.Kind.listeningWeek, NowPlayingShare.Kind.listeningToday]
    private static let weekInterval: TimeInterval = 15 * 60

    private func pruneCovers() {
        guard shelfBuilds == 0 else { return }
        var keep = Set<String>()
        if let artwork {
            keep.formUnion([artwork.artwork, artwork.thumbnail].compactMap(\.self))
        }
        if let shelf {
            keep.formUnion((shelf.recentlyPlayed + shelf.mostPlayed).compactMap(\.cover))
            keep.formUnion(shelf.favorites?.covers ?? [])
            keep.formUnion((shelf.mixes ?? []).flatMap(\.covers))
        }
        guard shelf != nil else { return }
        NowPlayingShare.pruneCovers(keeping: keep)
    }

    private static let shelfDelay: Duration = .seconds(1)
}
#endif
