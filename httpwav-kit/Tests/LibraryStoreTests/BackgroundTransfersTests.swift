import Foundation
import NavidromeKit
import Synchronization
import Testing
@testable import LibraryStore

private final class SystemTransfers: SongTransfers {
    private struct State: Sendable {
        var isHeld = true
        var requested: [String] = []
        var kept: Set<String>?
    }

    let limit = 100
    let continuesWithoutApp = true
    private let state = Mutex(State())

    var requested: [String] { state.withLock { $0.requested } }
    var kept: Set<String>? { state.withLock { $0.kept } }
    func release() { state.withLock { $0.isHeld = false } }

    func download(
        _ song: DownloadStore.Request, from client: SubsonicClient, to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws {
        state.withLock { $0.requested.append(song.trackID) }
        while state.withLock({ $0.isHeld }) { try await Task.sleep(for: .milliseconds(5)) }
        try DownloadServer.contents(of: song.trackID).write(to: destination)
    }

    func cancelAll(except trackIDs: Set<String>) async {
        state.withLock { $0.kept = trackIDs }
    }
}

private final class StubProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value ?? ""
        let isMissing = id == "missing"
        let body = isMissing
            ? Data(#"{"subsonic-response":{"status":"failed","version":"1.16.1","error":{"code":70,"message":"Gone"}}}"#.utf8)
            : DownloadServer.contents(of: id)
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": isMissing ? "application/json" : "audio/flac"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite("Downloads that continue without the app")
struct BackgroundTransfersTests {
    private static func request(_ id: String) -> DownloadStore.Request {
        DownloadStore.Request(trackID: id, suffix: "flac", size: 1000, allowsCellular: false)
    }

    private func eventually(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<500 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    @Test("Songs that were still on their way are picked up after a relaunch")
    func relaunch() async throws {
        let harness = try Harness()
        let ids = ["t1", "t2", "t3"]
        let before = SystemTransfers()
        let store = DownloadStore(client: harness.client, location: harness.location, transfers: before)
        await store.resume()
        await store.enqueue(ids.map(Self.request))
        #expect(await eventually { before.requested.count == 3 })

        let after = SystemTransfers()
        after.release()
        let relaunched = DownloadStore(client: harness.client, location: harness.location, transfers: after)
        await relaunched.resume()
        #expect(await eventually { relaunched.downloadedIDs == Set(ids) })
        #expect(after.requested.sorted() == ids)
        #expect(after.kept == Set(ids))

        let last = SystemTransfers()
        let finished = DownloadStore(client: harness.client, location: harness.location, transfers: last)
        await finished.resume()
        #expect(await finished.transfers().isEmpty)
        #expect(last.requested.isEmpty)
    }

    @Test("Cancelled songs don't come back after a relaunch")
    func cancelled() async throws {
        let harness = try Harness()
        let store = DownloadStore(client: harness.client, location: harness.location, transfers: SystemTransfers())
        await store.enqueue([Self.request("t1"), Self.request("t2")])
        await store.cancel(["t1"])

        let after = SystemTransfers()
        after.release()
        let relaunched = DownloadStore(client: harness.client, location: harness.location, transfers: after)
        await relaunched.resume()
        #expect(await eventually { relaunched.downloadedIDs == ["t2"] })
        #expect(after.requested == ["t2"])
    }

    @Test("The system's transfers deliver files and report the server's errors")
    func delivery() async throws {
        let harness = try Harness()
        let finished = harness.root.appending(path: "finished")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let transfers = BackgroundTransfers(configuration: configuration, finished: finished)
        let target = harness.root.appending(path: "song")

        try await transfers.download(Self.request("t1"), from: harness.client, to: target) { _, _ in }
        #expect(try Data(contentsOf: target) == DownloadServer.contents(of: "t1"))

        await #expect(throws: NavidromeError.self) {
            try await transfers.download(Self.request("missing"), from: harness.client, to: target) { _, _ in }
        }
    }

    @Test("After a relaunch for finished downloads, they count as settled only when the system has reported all of them")
    func waitsForEvents() throws {
        let harness = try Harness()
        let finished = harness.root.appending(path: "finished")
        #expect(BackgroundTransfers(configuration: .ephemeral, finished: finished).isSettled)
        let relaunched = BackgroundTransfers(configuration: .ephemeral, finished: finished, expectsEvents: true)
        #expect(!relaunched.isSettled)
        relaunched.urlSessionDidFinishEvents(forBackgroundURLSession: .shared)
        #expect(relaunched.isSettled)
    }

    @Test("A file that arrived while the app wasn't running is used")
    func arrived() async throws {
        let harness = try Harness()
        let finished = harness.root.appending(path: "finished")
        try FileManager.default.createDirectory(at: finished, withIntermediateDirectories: true)
        try Data([1, 2, 3]).write(to: finished.appending(path: "t1"))
        try Data([4]).write(to: finished.appending(path: "t2"))
        let transfers = BackgroundTransfers(configuration: .ephemeral, finished: finished)

        await transfers.cancelAll(except: ["t1"])
        #expect(!FileManager.default.fileExists(atPath: finished.appending(path: "t2").path))
        let target = harness.root.appending(path: "song")
        try await transfers.download(Self.request("t1"), from: harness.client, to: target) { _, _ in }
        #expect(try Data(contentsOf: target) == Data([1, 2, 3]))
    }
}
