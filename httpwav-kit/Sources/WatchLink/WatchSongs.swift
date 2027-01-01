import Foundation

public struct WatchSongDelivery: Sendable, Hashable {
    public var serverID: String
    public var trackID: String

    public init(serverID: String, trackID: String) {
        self.serverID = serverID
        self.trackID = trackID
    }

    public init?(metadata: [String: Any]?) {
        guard let serverID = metadata?[Self.serverKey] as? String, let trackID = metadata?[Self.trackKey] as? String else {
            return nil
        }
        self.init(serverID: serverID, trackID: trackID)
    }

    public var metadata: [String: Any] {
        [Self.serverKey: serverID, Self.trackKey: trackID]
    }

    private static let serverKey = "server"
    private static let trackKey = "track"
}

public struct WatchShelf: Sendable, Equatable {
    public struct Progress: Sendable, Equatable {
        public var stored: Int
        public var total: Int
        public var bytes: Int

        public init(stored: Int, total: Int, bytes: Int) {
            self.stored = stored
            self.total = total
            self.bytes = bytes
        }

        public var isComplete: Bool { stored == total }
        public var fraction: Double { total > 0 ? Double(stored) / Double(total) : 1 }
    }

    public private(set) var lists: [WatchTrackList]
    public private(set) var sizes: [String: Int]

    public init(lists: [WatchTrackList] = [], sizes: [String: Int] = [:]) {
        self.lists = lists
        self.sizes = sizes
    }

    public var bytes: Int { sizes.values.reduce(0, +) }

    public var missing: [String] {
        var seen = Set<String>()
        return lists.flatMap(\.tracks).map(\.id).filter { sizes[$0] == nil && seen.insert($0).inserted }
    }

    public func list(for collection: WatchCollection) -> WatchTrackList? {
        lists.first { $0.collection == collection }
    }

    public func progress(of collection: WatchCollection) -> Progress? {
        guard let list = list(for: collection) else { return nil }
        let trackIDs = Set(list.tracks.map(\.id))
        let stored = trackIDs.compactMap { sizes[$0] }
        return Progress(stored: stored.count, total: trackIDs.count, bytes: stored.reduce(0, +))
    }

    public func order(
        of list: WatchTrackList, startAt index: Int?, isShuffled: Bool = false, using generator: inout some RandomNumberGenerator
    ) -> WatchPlayOrder? {
        let stored = list.tracks.filter { sizes[$0.id] != nil }
        let start = index.map { list.tracks.prefix($0).count { sizes[$0.id] != nil } }
        return WatchPlayOrder(tracks: stored, startAt: start, isShuffled: isShuffled, using: &generator)
    }

    public mutating func keep(_ list: WatchTrackList) {
        if let index = lists.firstIndex(where: { $0.collection == list.collection }) {
            lists[index] = list
        } else {
            lists.append(list)
        }
    }

    public mutating func remove(_ collection: WatchCollection) {
        lists.removeAll { $0.collection == collection }
    }

    public mutating func store(_ trackID: String, bytes: Int) {
        sizes[trackID] = bytes
    }

    public mutating func dropUnused() -> [String] {
        let used = Set(lists.flatMap(\.tracks).map(\.id))
        let unused = sizes.keys.filter { !used.contains($0) }
        for trackID in unused { sizes[trackID] = nil }
        return unused
    }
}

public struct WatchSongFolder: Sendable {
    private let root: URL

    public init(root: URL) {
        self.root = root
    }

    public func file(trackID: String, serverID: String) -> URL {
        folder(serverID).appending(path: Self.name(trackID)).appendingPathExtension(Self.songExtension)
    }

    public func adopt(_ file: URL, for delivery: WatchSongDelivery) throws -> Int {
        try prepare(delivery.serverID)
        let destination = self.file(trackID: delivery.trackID, serverID: delivery.serverID)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: file, to: destination)
        return try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
    }

    public func shelf(serverID: String) -> WatchShelf {
        let lists = (try? Data(contentsOf: index(serverID))).flatMap { WatchWire.decode([WatchTrackList].self, from: $0) }
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder(serverID), includingPropertiesForKeys: [.fileSizeKey]
        )) ?? []
        var sizes: [String: Int] = [:]
        for file in files where file.pathExtension == Self.songExtension {
            guard let trackID = Self.identifier(file.deletingPathExtension().lastPathComponent) else { continue }
            sizes[trackID] = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return WatchShelf(lists: lists ?? [], sizes: sizes)
    }

    public func save(_ lists: [WatchTrackList], serverID: String) throws {
        try prepare(serverID)
        try JSONEncoder().encode(lists).write(to: index(serverID), options: .atomic)
    }

    public func remove(_ trackIDs: [String], serverID: String) {
        for trackID in trackIDs {
            try? FileManager.default.removeItem(at: file(trackID: trackID, serverID: serverID))
        }
    }

    public func trim(serverID: String, to limit: Int, keeping kept: Set<String> = []) {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder(serverID), includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        let dated = files.filter { $0.pathExtension == Self.songExtension }.map { file in
            (file, (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
        }
        for (file, _) in dated.sorted(by: { $0.1 > $1.1 }).dropFirst(limit) {
            guard let trackID = Self.identifier(file.deletingPathExtension().lastPathComponent), !kept.contains(trackID) else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    public func removeServers(except serverIDs: [String]) {
        let kept = Set(serverIDs.map(Self.name))
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for folder in folders where !kept.contains(folder.lastPathComponent) {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    private func prepare(_ serverID: String) throws {
        try FileManager.default.createDirectory(at: folder(serverID), withIntermediateDirectories: true)
        var root = root
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? root.setResourceValues(values)
    }

    private func folder(_ serverID: String) -> URL {
        root.appending(path: Self.name(serverID), directoryHint: .isDirectory)
    }

    private func index(_ serverID: String) -> URL {
        folder(serverID).appending(path: Self.indexName)
    }

    private static func name(_ identifier: String) -> String {
        identifier.utf8.map { byte in
            let digits = String(byte, radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
    }

    private static func identifier(_ name: String) -> String? {
        guard name.count.isMultiple(of: 2) else { return nil }
        var bytes: [UInt8] = []
        var rest = name[...]
        while !rest.isEmpty {
            guard let byte = UInt8(rest.prefix(2), radix: 16) else { return nil }
            bytes.append(byte)
            rest = rest.dropFirst(2)
        }
        return String(bytes: bytes, encoding: .utf8)
    }

    public static let songExtension = "mp3"
    private static let indexName = "lists.json"
}
