import Foundation
import NavidromeKit
import Synchronization

public final class BackgroundTransfers: NSObject, SongTransfers {
    private struct Waiter: Sendable {
        let token: UUID
        let request: URLRequest
        var task: URLSessionDownloadTask
        let progress: @Sendable (Int64, Int64?) -> Void
        let continuation: CheckedContinuation<URL, any Error>
    }

    private struct State: Sendable {
        var session: URLSession?
        var waiters: [String: Waiter] = [:]
        var hasDeliveredEvents = true
    }

    public let limit = 100
    public let continuesWithoutApp = true

    private let finished: URL
    private let state = Mutex(State())

    init(configuration: URLSessionConfiguration, finished: URL, expectsEvents: Bool = false) {
        self.finished = finished
        super.init()
        state.withLock { $0.hasDeliveredEvents = !expectsEvents }
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        state.withLock { $0.session = session }
    }

    // MARK: - One Session per Server

    private static let known = Mutex<[String: BackgroundTransfers]>([:])
    private static let expected = Mutex<Set<String>>([])

    public static func shared(for location: LibraryLocation) -> BackgroundTransfers {
        let identifier = "\(Bundle.main.bundleIdentifier ?? "httpwav").downloads.\(location.serverID)"
        return known.withLock { known in
            if let transfers = known[identifier] { return transfers }
            let configuration = URLSessionConfiguration.background(withIdentifier: identifier)
            configuration.sessionSendsLaunchEvents = true
            configuration.httpMaximumConnectionsPerHost = connections
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.urlCache = nil
            let transfers = BackgroundTransfers(
                configuration: configuration,
                finished: DownloadStore.directory(for: location).appending(path: ".finished"),
                expectsEvents: expected.withLock { $0.remove(identifier) != nil }
            )
            known[identifier] = transfers
            return transfers
        }
    }

    // MARK: - Events While the App Is in the Background

    public static func expectEvents(for identifier: String) {
        known.withLock { known in
            if let transfers = known[identifier] {
                transfers.state.withLock { $0.hasDeliveredEvents = false }
            } else {
                expected.withLock { _ = $0.insert(identifier) }
            }
        }
    }

    public static func waitForEvents(for identifier: String) async {
        guard let transfers = known.withLock({ $0[identifier] }) else { return }
        for _ in 0..<attempts where !transfers.isSettled {
            try? await Task.sleep(for: interval)
        }
        try? await Task.sleep(for: interval)
    }

    var isSettled: Bool {
        guard state.withLock({ $0.hasDeliveredEvents }) else { return false }
        return ((try? FileManager.default.contentsOfDirectory(atPath: finished.path)) ?? []).isEmpty
    }

    // MARK: - Downloading

    public func download(
        _ song: DownloadStore.Request, from client: SubsonicClient, to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws {
        let key = Self.key(song.trackID)
        if try claim(key, to: destination) { return }
        guard let session = state.withLock({ $0.session }) else { throw CancellationError() }
        let running = await session.allTasks
            .first { $0.taskDescription == key && $0.state != .completed && $0.state != .canceling } as? URLSessionDownloadTask

        var request = client.downloadRequest(songID: song.trackID)
        request.allowsExpensiveNetworkAccess = song.allowsCellular
        request.allowsConstrainedNetworkAccess = song.allowsCellular

        let token = UUID()
        let file = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let waiter = Waiter(
                    token: token, request: request, task: running ?? Self.makeTask(request, key: key, in: session),
                    progress: progress, continuation: continuation
                )
                let replaced = state.withLock { $0.waiters.updateValue(waiter, forKey: key) }
                replaced?.continuation.resume(throwing: CancellationError())
                begin(key, token: token, in: session)
            }
        } onCancel: {
            abandon(key, token: token)
        }
        try move(file, to: destination)
    }

    public func cancelAll(except trackIDs: Set<String>) async {
        guard let session = state.withLock({ $0.session }) else { return }
        let keys = Set(trackIDs.map(Self.key))
        for task in await session.allTasks where !keys.contains(task.taskDescription ?? "") { task.cancel() }
        let files = (try? FileManager.default.contentsOfDirectory(atPath: finished.path)) ?? []
        for file in files where !keys.contains(file) {
            try? FileManager.default.removeItem(at: finished.appending(path: file))
        }
    }

    private func begin(_ key: String, token: UUID, in session: URLSession) {
        if Task.isCancelled { return abandon(key, token: token) }
        let file = finished.appending(path: key)
        if FileManager.default.fileExists(atPath: file.path) { return succeed(key, file: file, task: nil) }
        let task = state.withLock { state -> URLSessionDownloadTask? in
            guard var waiter = state.waiters[key], waiter.token == token else { return nil }
            if waiter.task.state == .completed {
                waiter.task = Self.makeTask(waiter.request, key: key, in: session)
                state.waiters[key] = waiter
            }
            return waiter.task
        }
        task?.resume()
    }

    private func abandon(_ key: String, token: UUID) {
        let waiter = state.withLock { state -> Waiter? in
            guard state.waiters[key]?.token == token else { return nil }
            return state.waiters.removeValue(forKey: key)
        }
        waiter?.task.cancel()
        waiter?.continuation.resume(throwing: CancellationError())
    }

    private func succeed(_ key: String, file: URL, task: URLSessionTask?) {
        guard let waiter = state.withLock({ $0.waiters.removeValue(forKey: key) }) else { return }
        if waiter.task.taskIdentifier != task?.taskIdentifier { waiter.task.cancel() }
        waiter.continuation.resume(returning: file)
    }

    private func fail(_ key: String, _ error: any Error, task: URLSessionTask) {
        let waiter = state.withLock { state -> Waiter? in
            guard state.waiters[key]?.task.taskIdentifier == task.taskIdentifier else { return nil }
            return state.waiters.removeValue(forKey: key)
        }
        waiter?.continuation.resume(throwing: error)
    }

    private func restart(_ key: String, after task: URLSessionTask, in session: URLSession) {
        let next = state.withLock { state -> URLSessionDownloadTask? in
            guard var waiter = state.waiters[key], waiter.task.taskIdentifier == task.taskIdentifier else { return nil }
            waiter.task = Self.makeTask(waiter.request, key: key, in: session)
            state.waiters[key] = waiter
            return waiter.task
        }
        next?.resume()
    }

    private static func makeTask(_ request: URLRequest, key: String, in session: URLSession) -> URLSessionDownloadTask {
        let task = session.downloadTask(with: request)
        task.taskDescription = key
        return task
    }

    // MARK: - Files

    private func claim(_ key: String, to destination: URL) throws -> Bool {
        let file = finished.appending(path: key)
        guard FileManager.default.fileExists(atPath: file.path) else { return false }
        try move(file, to: destination)
        return true
    }

    private func move(_ file: URL, to destination: URL) throws {
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: file, to: destination)
    }

    private static func key(_ trackID: String) -> String {
        DownloadStore.fileName(trackID: trackID, suffix: "")
    }

    private static let connections = 2
    private static let attempts = 100
    private static let interval: Duration = .milliseconds(100)
}

extension BackgroundTransfers: URLSessionDownloadDelegate {
    public func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL
    ) {
        guard let key = downloadTask.taskDescription, !key.isEmpty else { return }
        do {
            try SubsonicClient.checkDownload(downloadTask.response, file: location)
            try FileManager.default.createDirectory(at: finished, withIntermediateDirectories: true)
            let file = finished.appending(path: key)
            try move(location, to: file)
            succeed(key, file: file, task: downloadTask)
        } catch {
            fail(key, error, task: downloadTask)
        }
    }

    public func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        guard let key = downloadTask.taskDescription, let waiter = state.withLock({ $0.waiters[key] }) else { return }
        waiter.progress(totalBytesWritten, totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : nil)
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let error, let key = task.taskDescription else { return }
        guard let error = error as? URLError else { return fail(key, error, task: task) }
        if error.code == .cancelled {
            restart(key, after: task, in: session)
        } else {
            fail(key, NavidromeError.transport(error.code), task: task)
        }
    }

    public func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        state.withLock { $0.hasDeliveredEvents = true }
    }
}
