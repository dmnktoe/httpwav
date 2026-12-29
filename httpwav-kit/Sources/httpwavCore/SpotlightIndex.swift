import CoreSpotlight
import Foundation
import LibraryStore
import OSLog
import SwiftData
import UniformTypeIdentifiers

final class SpotlightIndex {
    private nonisolated static let log = Logger(subsystem: AppProfile.bundleID, category: "Spotlight")

    private var task: Task<Void, Never>?

    private var isAvailable: Bool {
        CSSearchableIndex.isIndexingAvailable() && AppProfile.demoTrackCount == nil
            && Bundle.main.bundleURL.pathExtension == "app"
    }

    func update(_ session: AppModel.Session) {
        guard isAvailable, session.content.isLoaded else { return }
        let source = Source(
            location: session.library.location, container: session.library.container,
            albums: session.content.albums, artistCovers: session.content.artistCovers, covers: session.covers
        )
        run { await Self.update(source) }
    }

    func remove(_ location: LibraryLocation) {
        guard isAvailable else { return }
        run { await Self.remove(location) }
    }

    private func run(_ work: @escaping @Sendable () async -> Void) {
        let previous = task
        task = Task(priority: .utility) {
            await previous?.value
            await work()
        }
    }

    // MARK: - Away from the Main Actor

    private nonisolated struct Source: Sendable {
        let location: LibraryLocation
        let container: ModelContainer
        let albums: [AlbumRow]
        let artistCovers: ArtistCovers
        let covers: CoverArtCache
    }

    @concurrent
    private nonisolated static func update(_ source: Source) async {
        let file = stateFile(source.location)
        var known = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        guard let entries = entries(source) else { return }
        let changes = SpotlightEntry.changes(from: known, to: entries)
        guard !changes.updated.isEmpty || !changes.removed.isEmpty else { return }

        do {
            if !changes.removed.isEmpty {
                try await index().deleteSearchableItems(withIdentifiers: changes.removed)
                for identifier in changes.removed { known[identifier] = nil }
                save(known, to: file)
            }
            for start in stride(from: 0, to: changes.updated.count, by: batchSize) {
                let batch = changes.updated[start..<min(start + batchSize, changes.updated.count)]
                try await index().indexSearchableItems(batch.map { item($0, covers: source.covers) })
                for entry in batch { known[entry.link.identifier] = entry.fingerprint }
                save(known, to: file)
            }
            log.info("Spotlight: \(changes.updated.count) entries updated, \(changes.removed.count) removed")
        } catch {
            log.error("Spotlight: indexing failed: \(String(describing: error), privacy: .private)")
        }
    }

    @concurrent
    private nonisolated static func remove(_ location: LibraryLocation) async {
        try? FileManager.default.removeItem(at: stateFile(location))
        do {
            try await index().deleteSearchableItems(withDomainIdentifiers: [location.serverID])
        } catch {
            log.error("Spotlight: removing a server failed: \(String(describing: error), privacy: .private)")
        }
    }

    private nonisolated static func entries(_ source: Source) -> [SpotlightEntry]? {
        let stored = FetchDescriptor<LibraryPlaylist>()
        guard let playlists = try? ModelContext(source.container).fetch(stored) else { return nil }
        let serverID = source.location.serverID

        func entry(_ kind: SpotlightLink.Kind, _ id: String, _ title: String, _ subtitle: String, _ cover: String?) -> SpotlightEntry {
            SpotlightEntry(
                link: SpotlightLink(serverID: serverID, kind: kind, itemID: id), title: title, subtitle: subtitle,
                coverID: cover, hasCover: cover.map { source.covers.isStored(id: $0, size: .grid) } ?? false
            )
        }

        var entries = source.albums.filter { !$0.name.isEmpty }.map { entry(.album, $0.id, $0.name, $0.artist, $0.coverArt) }
        var artists = Set<String>()
        for album in source.albums where !album.artist.isEmpty && artists.insert(album.artistKey).inserted {
            let cover = source.artistCovers.coverArt(artistKey: album.artistKey)
            entries.append(entry(.artist, album.artistKey, album.artist, String(localized: "Artist"), cover))
        }
        entries += playlists.map { entry(.playlist, $0.id, $0.name, String(localized: "Playlist"), $0.coverArt) }
        return entries
    }

    private nonisolated static func item(_ entry: SpotlightEntry, covers: CoverArtCache) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: entry.link.kind == .playlist ? .playlist : .audio)
        attributes.displayName = entry.title
        attributes.title = entry.title
        attributes.contentDescription = entry.subtitle
        if entry.link.kind == .album {
            attributes.album = entry.title
            attributes.artist = entry.subtitle
        }
        if let cover = entry.coverID {
            attributes.thumbnailData = covers.storedThumbnail(id: cover, size: .grid, pixels: thumbnailPixels)
        }
        let item = CSSearchableItem(
            uniqueIdentifier: entry.link.identifier, domainIdentifier: entry.link.serverID, attributeSet: attributes
        )
        item.expirationDate = .distantFuture
        return item
    }

    private nonisolated static func index() -> CSSearchableIndex {
        CSSearchableIndex(name: "Library")
    }

    private nonisolated static func stateFile(_ location: LibraryLocation) -> URL {
        location.supportDirectory.appending(path: "spotlight.json")
    }

    private nonisolated static func save(_ known: [String: String], to file: URL) {
        try? JSONEncoder().encode(known).write(to: file, options: .atomic)
    }

    private nonisolated static let batchSize = 200
    private nonisolated static let thumbnailPixels = 180
}
