import Foundation

public struct WatchPlayOrder: Sendable, Equatable {
    public private(set) var entries: [WatchQueueEntry]
    public private(set) var index: Int
    public private(set) var isShuffled: Bool
    public var repeatMode: WatchPlayer.RepeatMode

    public init?(
        tracks: [WatchTrack], startAt start: Int?, isShuffled: Bool = false, repeatMode: WatchPlayer.RepeatMode = .off,
        using generator: inout some RandomNumberGenerator
    ) {
        guard !tracks.isEmpty else { return nil }
        entries = tracks.enumerated().map { WatchQueueEntry(id: $0.offset, track: $0.element) }
        let first = isShuffled ? Int.random(in: tracks.indices, using: &generator) : 0
        index = start.map { min(max($0, 0), tracks.count - 1) } ?? first
        self.isShuffled = false
        self.repeatMode = repeatMode
        setShuffled(isShuffled, using: &generator)
    }

    public var current: WatchQueueEntry { entries[index] }
    public var upcoming: ArraySlice<WatchQueueEntry> { entries[(index + 1)...] }
    public var canSkip: Bool { index + 1 < entries.count || repeatMode == .all }

    public mutating func skip() -> Bool {
        if index + 1 < entries.count {
            index += 1
            return true
        }
        guard repeatMode == .all else { return false }
        index = 0
        return true
    }

    public mutating func skip(where isPlayable: (WatchTrack) -> Bool) -> Bool {
        guard let next = upcoming.first(where: { isPlayable($0.track) }) else { return false }
        return jump(to: next.id)
    }

    public mutating func finishTrack() -> Bool {
        repeatMode == .one || skip()
    }

    public mutating func goBack() {
        if index > 0 {
            index -= 1
        } else if repeatMode == .all {
            index = entries.count - 1
        }
    }

    public mutating func jump(to entryID: Int) -> Bool {
        guard let target = entries.firstIndex(where: { $0.id == entryID }) else { return false }
        index = target
        return true
    }

    public mutating func setShuffled(_ isShuffled: Bool, using generator: inout some RandomNumberGenerator) {
        guard isShuffled != self.isShuffled else { return }
        self.isShuffled = isShuffled
        let current = current
        if isShuffled {
            entries.remove(at: index)
            entries.shuffle(using: &generator)
            entries.insert(current, at: 0)
            index = 0
        } else {
            entries.sort { $0.id < $1.id }
            index = entries.firstIndex { $0.id == current.id } ?? 0
        }
    }

    public mutating func setStarred(_ isStarred: Bool, trackID: String) {
        for index in entries.indices where entries[index].track.id == trackID {
            entries[index].track.isStarred = isStarred
        }
    }
}
