import Foundation
import NavidromeKit

public protocol SongTransfers: Sendable {
    var limit: Int { get }
    var continuesWithoutApp: Bool { get }

    func download(
        _ song: DownloadStore.Request,
        from client: SubsonicClient,
        to destination: URL,
        progress: @escaping @Sendable (_ received: Int64, _ expected: Int64?) -> Void
    ) async throws

    func cancelAll(except trackIDs: Set<String>) async
}

struct ForegroundTransfers: SongTransfers {
    let limit: Int
    let continuesWithoutApp = false

    func download(
        _ song: DownloadStore.Request, from client: SubsonicClient, to destination: URL,
        progress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws {
        try await client.downloadSong(id: song.trackID, to: destination, progress: progress)
    }

    func cancelAll(except trackIDs: Set<String>) async {}
}
