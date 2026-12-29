#if os(watchOS)
import Foundation
import WatchLink
import WatchServer

final class WatchSongLoader {
    var server: WatchServer? {
        didSet {
            guard server?.serverID != oldValue?.serverID else { return }
            loading.values.forEach { $0.cancel() }
            loading = [:]
            folder.removeServers(except: server.map { [$0.serverID] } ?? [])
        }
    }

    private let folder = WatchSongFolder(root: .cachesDirectory.appending(path: "Streamed", directoryHint: .isDirectory))
    private var loading: [String: Task<URL?, Never>] = [:]

    func stored(_ trackID: String) -> URL? {
        guard let server else { return nil }
        let file = folder.file(trackID: trackID, serverID: server.serverID)
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    func load(_ trackID: String) async -> URL? {
        if let file = stored(trackID) { return file }
        guard let server else { return nil }
        let folder = folder
        let task = loading[trackID] ?? Task {
            guard let download = try? await server.loadSong(trackID), !Task.isCancelled else { return nil }
            let delivery = WatchSongDelivery(serverID: server.serverID, trackID: trackID)
            guard (try? folder.adopt(download, for: delivery)) != nil else { return nil }
            folder.trim(serverID: server.serverID, to: Self.limit, keeping: [trackID])
            return folder.file(trackID: trackID, serverID: server.serverID)
        }
        loading[trackID] = task
        let file = await task.value
        if loading[trackID] == task { loading[trackID] = nil }
        return file
    }

    private static let limit = 40
}
#endif
