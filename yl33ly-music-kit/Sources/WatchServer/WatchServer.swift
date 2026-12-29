import Foundation
import NavidromeKit
import NowPlayingShare
import WatchLink

public struct WatchServer: Sendable {
    public let serverID: String
    private let client: SubsonicClient

    public init(signIn: WatchSignIn, transport: any HTTPTransport = SubsonicClient.defaultSession) {
        let configuration = ServerConfiguration(baseURL: signIn.baseURL, username: signIn.username, password: signIn.password)
        serverID = configuration.serverID
        client = SubsonicClient(configuration: configuration, transport: transport)
    }

    public func check() async throws {
        try await client.ping()
    }

    // MARK: - Library

    public func library() async throws -> WatchLibrary {
        async let recent = client.albumList(.recentlyPlayed, size: WatchLibrary.recentAlbumLimit)
        async let playlists = client.playlists()
        async let starred = client.starred()
        return try await WatchLibrary(
            recentAlbums: recent.map(Self.item),
            playlists: playlists.prefix(WatchLibrary.playlistLimit).map(Self.item),
            smartLists: [WatchSmartListSummary(list: .favorites, count: starred.songs.count)]
        )
    }

    public func tracks(of collection: WatchCollection) async throws -> WatchTrackList? {
        switch collection {
        case .album(let id):
            let detail = try await client.album(id: id)
            let album = detail.album
            return Self.list(
                collection, title: album.name, subtitle: album.artist ?? "", cover: album.coverArt, songs: detail.songs
            )
        case .playlist(let id):
            let detail = try await client.playlist(id: id)
            return Self.list(collection, title: detail.playlist.name, cover: detail.playlist.coverArt, songs: detail.songs)
        case .smartList(.favorites):
            return Self.list(collection, songs: try await client.starred().songs)
        case .smartList:
            return nil
        }
    }

    public func cover(id: String, pixels: Int) async throws -> WatchCoverImage? {
        let data = try await client.coverArt(id: id, size: pixels)
        return await WidgetArtwork.scaled(data, pixels: pixels).map { WatchCoverImage(jpeg: $0.jpeg, tint: $0.tint) }
    }

    private static func item(_ album: Album) -> WatchItem {
        WatchItem(id: album.id, title: album.name, subtitle: album.artist ?? "", cover: album.coverArt)
    }

    private static func item(_ playlist: Playlist) -> WatchItem {
        WatchItem(id: playlist.id, title: playlist.name, cover: playlist.coverArt, count: playlist.songCount)
    }

    private static func list(
        _ collection: WatchCollection, title: String = "", subtitle: String = "", cover: String? = nil, songs: [Song]
    ) -> WatchTrackList {
        let tracks = songs.prefix(WatchTrackList.limit).map { song in
            WatchTrack(
                id: song.id, title: song.title, artist: song.artist ?? "", duration: song.duration, cover: song.coverArt,
                isStarred: song.isStarred
            )
        }
        return WatchTrackList(
            collection: collection, title: title, subtitle: subtitle, cover: cover ?? tracks.lazy.compactMap(\.cover).first,
            tracks: tracks, total: songs.count
        )
    }

    // MARK: - Songs

    public func loadSong(_ trackID: String) async throws -> URL {
        let (download, response) = try await URLSession.shared.download(
            from: client.streamURL(songID: trackID, request: Self.format)
        )
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.mimeType?.hasPrefix("audio/") == true
        else {
            try? FileManager.default.removeItem(at: download)
            throw URLError(.badServerResponse)
        }
        return download
    }

    public func setFavorite(_ isStarred: Bool, trackID: String) async throws {
        if isStarred {
            try await client.star(songIDs: [trackID])
        } else {
            try await client.unstar(songIDs: [trackID])
        }
    }

    public func report(_ play: WatchPlay) async throws {
        try await client.scrobble(songID: play.trackID, at: play.playedAt)
    }

    private static let format = StreamRequest(format: .transcoded(StreamRequest.transcodedFormat), maxBitRate: 128)
}

extension WatchSignIn {
    public var serverID: String {
        ServerConfiguration(baseURL: baseURL, username: username, password: password).serverID
    }

    public var watchAccount: WatchAccount {
        WatchAccount(name: name, serverID: serverID, knownServerIDs: [serverID])
    }
}
