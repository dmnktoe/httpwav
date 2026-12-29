import Foundation
import NavidromeKit
import Synchronization
import Testing
import WatchLink
import WatchServer

@Suite("The watch talking to the server itself")
struct WatchServerTests {
    private static let signIn = WatchSignIn(
        baseURL: URL(string: "https://music.example.com")!, username: "anna", password: "sesame", name: "Home"
    )

    private static func song(_ id: String, starred: Bool = false) -> String {
        """
        {"id":"\(id)","title":"Song \(id)","artist":"Band","duration":200,"coverArt":"c-\(id)"\(starred ? ",\"starred\":\"2026-01-01T00:00:00Z\"" : "")}
        """
    }

    private static func server(_ answers: [String: String]) -> (WatchServer, Answers) {
        let transport = Answers(answers)
        return (WatchServer(signIn: signIn, transport: transport), transport)
    }

    @Test("The library has recent albums, playlists and the favorites")
    func library() async throws {
        let (server, _) = Self.server([
            "getAlbumList2": #""albumList2":{"album":[{"id":"a1","name":"First","artist":"Band","coverArt":"c1","songCount":2,"duration":400}]}"#,
            "getPlaylists": #""playlists":{"playlist":[{"id":"p1","name":"Run","songCount":3,"duration":600,"coverArt":"c2"}]}"#,
            "getStarred2": #""starred2":{"song":[\#(Self.song("s1", starred: true))]}"#,
        ])
        let library = try await server.library()
        #expect(library.recentAlbums == [WatchItem(id: "a1", title: "First", subtitle: "Band", cover: "c1")])
        #expect(library.playlists == [WatchItem(id: "p1", title: "Run", cover: "c2", count: 3)])
        #expect(library.smartLists == [WatchSmartListSummary(list: .favorites, count: 1)])
        #expect(library.stations.isEmpty)
    }

    @Test("A playlist keeps its order, and a long one says how much is hidden")
    func playlist() async throws {
        let songs = (0..<120).map { Self.song("s\($0)") }.joined(separator: ",")
        let (server, _) = Self.server([
            "getPlaylist": #""playlist":{"id":"p1","name":"Run","songCount":120,"duration":600,"entry":[\#(songs)]}"#,
        ])
        let list = try #require(try await server.tracks(of: .playlist("p1")))
        #expect(list.title == "Run")
        #expect(list.tracks.count == WatchTrackList.limit)
        #expect(list.tracks.prefix(2).map(\.id) == ["s0", "s1"])
        #expect(list.hiddenCount == 20)
        #expect(list.cover == "c-s0")
    }

    @Test("Favorites are marked as such")
    func favorites() async throws {
        let (server, _) = Self.server(["getStarred2": #""starred2":{"song":[\#(Self.song("s1", starred: true))]}"#])
        let list = try #require(try await server.tracks(of: .smartList(.favorites)))
        #expect(list.tracks.map(\.isStarred) == [true])
    }

    @Test("Lists only the iPhone can build are not offered")
    func phoneLists() async throws {
        let (server, transport) = Self.server([:])
        #expect(try await server.tracks(of: .smartList(.topRated)) == nil)
        #expect(transport.endpoints.isEmpty)
    }

    @Test("A rejected password is an error, not an empty library")
    func wrongPassword() async {
        let transport = Answers([:], error: #""error":{"code":40,"message":"Wrong username or password"}"#)
        let server = WatchServer(signIn: Self.signIn, transport: transport)
        await #expect(throws: NavidromeError.self) { try await server.check() }
        await #expect(throws: NavidromeError.self) { _ = try await server.library() }
    }

    @Test("Favorites and plays go straight to the server")
    func changes() async throws {
        let (server, transport) = Self.server([:])
        try await server.setFavorite(true, trackID: "s1")
        try await server.setFavorite(false, trackID: "s1")
        try await server.report(WatchPlay(serverID: server.serverID, trackID: "s1", playedAt: Date()))
        #expect(transport.endpoints == ["star", "unstar", "scrobble"])
    }

    @Test("The watch and the iPhone give a server the same id")
    func serverID() {
        let configuration = ServerConfiguration(baseURL: Self.signIn.baseURL, username: "anna", password: "other")
        #expect(Self.signIn.serverID == configuration.serverID)
        #expect(Self.signIn.watchAccount.knownServerIDs == [configuration.serverID])
    }
}

private final class Answers: HTTPTransport {
    private let answers: [String: String]
    private let error: String?
    private let log = Mutex<[String]>([])

    init(_ answers: [String: String], error: String? = nil) {
        self.answers = answers
        self.error = error
    }

    var endpoints: [String] { log.withLock { $0 } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = try #require(request.url)
        let endpoint = url.deletingPathExtension().lastPathComponent
        log.withLock { $0.append(endpoint) }
        let payload = error ?? answers[endpoint]
        let status = error == nil ? "ok" : "failed"
        let body = #"{"subsonic-response":{"status":"\#(status)","version":"1.16.1"\#(payload.map { "," + $0 } ?? "")}}"#
        let response = try #require(HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]
        ))
        return (Data(body.utf8), response)
    }
}
