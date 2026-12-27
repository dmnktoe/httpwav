import Foundation

public struct WatchPlay: Codable, Sendable, Equatable {
    public var serverID: String
    public var trackID: String
    public var playedAt: Date

    public init(serverID: String, trackID: String, playedAt: Date) {
        self.serverID = serverID
        self.trackID = trackID
        self.playedAt = playedAt
    }
}

public struct WatchListen: Sendable, Equatable {
    public let trackID: String
    private let threshold: TimeInterval
    private var listened: TimeInterval = 0
    private var startedAt: Date?
    private var runningSince: Date?
    private var isCounted = false

    public init(trackID: String, duration: TimeInterval) {
        self.trackID = trackID
        threshold = duration > 0 ? min(duration / 2, Self.longestThreshold) : Self.longestThreshold
    }

    public mutating func update(isPlaying: Bool, at date: Date) -> Date? {
        if let runningSince { listened += max(0, date.timeIntervalSince(runningSince)) }
        runningSince = isPlaying ? date : nil
        if isPlaying, startedAt == nil { startedAt = date }
        guard !isCounted, listened >= threshold, let startedAt else { return nil }
        isCounted = true
        return startedAt
    }

    private static let longestThreshold: TimeInterval = 240
}

extension WatchWire {
    public static let playKey = "play"

    public static func userInfo(for play: WatchPlay) -> [String: Any]? {
        encode(play).map { [playKey: $0] }
    }

    public static func play(in userInfo: [String: Any]) -> WatchPlay? {
        (userInfo[playKey] as? Data).flatMap { decode(WatchPlay.self, from: $0) }
    }
}
