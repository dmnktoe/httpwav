#if os(iOS)
import Foundation
import NavidromeKit
import OSLog
import UIKit
import WatchConnectivity
import WatchLink
import yl33lyMusicCore

final class WatchSongSender {
    private static let log = Logger(subsystem: AppProfile.bundleID, category: "Watch")

    private struct Source {
        var serverID: String
        var client: SubsonicClient
    }

    private var source: Source?
    private var wanted = Set<String>()
    private var pending: [String] = []
    private var loadingID: String?
    private var task: Task<Void, Never>?
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private var hasCleanedUp = false

    func send(_ trackIDs: [String], serverID: String, client: SubsonicClient) {
        let isSameServer = source?.serverID == serverID
        source = Source(serverID: serverID, client: client)
        wanted = Set(trackIDs)
        removeLeftovers()
        var underway = Set<String>()
        for transfer in WCSession.default.outstandingFileTransfers {
            guard let delivery = WatchSongDelivery(metadata: transfer.file.metadata) else { continue }
            if delivery.serverID == serverID, wanted.contains(delivery.trackID) {
                underway.insert(delivery.trackID)
            } else {
                transfer.cancel()
            }
        }
        if isSameServer, let loadingID { underway.insert(loadingID) }
        pending = trackIDs.filter { !underway.contains($0) }
        sendNext()
    }

    func stop() {
        source = nil
        wanted = []
        pending = []
    }

    func sendNext() {
        guard task == nil, hasWork else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in self?.endBackgroundTask() }
        task = Task {
            await work()
            task = nil
            endBackgroundTask()
        }
    }

    private var hasWork: Bool {
        source != nil && !pending.isEmpty && WCSession.default.activationState == .activated
            && WCSession.default.outstandingFileTransfers.count < Self.transferLimit
    }

    private func work() async {
        while hasWork, let source {
            let trackID = pending.removeFirst()
            loadingID = trackID
            defer { loadingID = nil }
            do {
                let file = try await Self.load(source.client.streamURL(songID: trackID, request: Self.format))
                guard self.source?.serverID == source.serverID, wanted.contains(trackID),
                      WCSession.default.activationState == .activated
                else {
                    try? FileManager.default.removeItem(at: file)
                    continue
                }
                let delivery = WatchSongDelivery(serverID: source.serverID, trackID: trackID)
                WCSession.default.transferFile(file, metadata: delivery.metadata)
            } catch let error as URLError {
                Self.log.error("Song for the watch not loaded: \(error.code.rawValue, privacy: .public)")
                guard error.code == .badServerResponse else { return }
            } catch {
                Self.log.error("Song for the watch not stored")
                return
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func removeLeftovers() {
        guard !hasCleanedUp else { return }
        hasCleanedUp = true
        let used = Set(WCSession.default.outstandingFileTransfers.map(\.file.fileURL.lastPathComponent))
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where !used.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    @concurrent
    private nonisolated static func load(_ url: URL) async throws -> URL {
        let (download, response) = try await URLSession.shared.download(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.mimeType?.hasPrefix("audio/") == true
        else {
            try? FileManager.default.removeItem(at: download)
            throw URLError(.badServerResponse)
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: UUID().uuidString).appendingPathExtension(WatchSongFolder.songExtension)
        try FileManager.default.moveItem(at: download, to: file)
        return file
    }

    private nonisolated static var folder: URL {
        URL.cachesDirectory.appending(path: "WatchSongs", directoryHint: .isDirectory)
    }

    private static let format = StreamRequest(format: .transcoded(StreamRequest.transcodedFormat), maxBitRate: 128)
    private static let transferLimit = 12
}
#endif
