#if os(iOS)
import AppIntents
import LibraryStore
import yl33lyMusicCore

private nonisolated enum Suggestions {
    static let limit = 50
}

// MARK: - Album

public struct AlbumEntity: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Album"
    public static let defaultQuery = AlbumQuery()

    public let id: String
    public let name: String
    public let artist: String

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(artist)")
    }

    init(_ album: AlbumRow) {
        id = album.id
        name = album.name
        artist = album.artist
    }
}

public struct AlbumQuery: EntityStringQuery {
    public init() {}

    @MainActor
    public func entities(for identifiers: [String]) async throws -> [AlbumEntity] {
        let wanted = Set(identifiers)
        return try await ShortcutLibrary.session().content.albums.filter { wanted.contains($0.id) }.map { AlbumEntity($0) }
    }

    @MainActor
    public func entities(matching string: String) async throws -> [AlbumEntity] {
        try await ShortcutLibrary.search(string).albums.map { AlbumEntity($0) }
    }

    @MainActor
    public func suggestedEntities() async throws -> [AlbumEntity] {
        let albums = try await ShortcutLibrary.session().content.albums
        return albums
            .sorted { ($0.dateAdded ?? .distantPast) > ($1.dateAdded ?? .distantPast) }
            .prefix(Suggestions.limit)
            .map { AlbumEntity($0) }
    }
}

// MARK: - Artist

public struct ArtistEntity: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Artist"
    public static let defaultQuery = ArtistQuery()

    public let id: String
    public let name: String

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

public struct ArtistQuery: EntityStringQuery {
    public init() {}

    @MainActor
    public func entities(for identifiers: [String]) async throws -> [ArtistEntity] {
        let albums = try await ShortcutLibrary.session().content.albums
        return identifiers.compactMap { key in
            albums.first { $0.artistKey == key }.map { ArtistEntity(id: key, name: $0.artist) }
        }
    }

    @MainActor
    public func entities(matching string: String) async throws -> [ArtistEntity] {
        try await ShortcutLibrary.search(string).artists.map { ArtistEntity(id: $0.id, name: $0.name) }
    }

    @MainActor
    public func suggestedEntities() async throws -> [ArtistEntity] {
        let content = try await ShortcutLibrary.session().content
        var plays: [String: Int] = [:]
        for track in content.tracks { plays[track.albumArtistKey, default: 0] += track.playCount }
        var names: [String: String] = [:]
        for album in content.albums where !album.artist.isEmpty { names[album.artistKey] = album.artist }
        return names
            .map { ArtistEntity(id: $0.key, name: $0.value) }
            .sorted { (plays[$0.id] ?? 0, $1.name) > (plays[$1.id] ?? 0, $0.name) }
            .prefix(Suggestions.limit)
            .map { $0 }
    }
}

// MARK: - Playlist

public struct PlaylistEntity: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Playlist"
    public static let defaultQuery = PlaylistQuery()

    public let id: String
    public let name: String

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

public struct PlaylistQuery: EntityStringQuery {
    public init() {}

    @MainActor
    public func entities(for identifiers: [String]) async throws -> [PlaylistEntity] {
        let wanted = Set(identifiers)
        return try await suggestedEntities().filter { wanted.contains($0.id) }
    }

    @MainActor
    public func entities(matching string: String) async throws -> [PlaylistEntity] {
        try await ShortcutLibrary.search(string).playlists.map { PlaylistEntity(id: $0.id, name: $0.name) }
    }

    @MainActor
    public func suggestedEntities() async throws -> [PlaylistEntity] {
        let session = try await ShortcutLibrary.session()
        return ShortcutLibrary.playlists(in: session).map { PlaylistEntity(id: $0.id, name: $0.name) }
    }
}
#endif
