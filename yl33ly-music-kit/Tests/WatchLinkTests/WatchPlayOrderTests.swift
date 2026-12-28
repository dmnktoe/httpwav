import Testing
import WatchLink

@Suite("Play order on the watch")
struct WatchPlayOrderTests {
    private static let tracks = (0..<6).map { WatchTrack(id: "t\($0)", title: "", artist: "") }

    private static func order(
        startAt: Int? = nil, isShuffled: Bool = false, repeatMode: WatchPlayer.RepeatMode = .off
    ) throws -> WatchPlayOrder {
        var generator = SystemRandomNumberGenerator()
        return try #require(WatchPlayOrder(
            tracks: tracks, startAt: startAt, isShuffled: isShuffled, repeatMode: repeatMode, using: &generator
        ))
    }

    @Test("Nothing to play gives no order")
    func empty() {
        var generator = SystemRandomNumberGenerator()
        #expect(WatchPlayOrder(tracks: [], startAt: nil, using: &generator) == nil)
    }

    @Test("Plays in order from the chosen song and ends after the last")
    func plain() throws {
        var order = try Self.order(startAt: 4)
        #expect(order.current.id == 4)
        #expect(order.upcoming.map(\.id) == [5])
        let didContinue1 = order.finishTrack()
        #expect(didContinue1)
        #expect(!order.canSkip)
        let didContinue2 = order.finishTrack()
        #expect(!didContinue2)
        #expect(order.current.id == 5)
    }

    @Test("Repeating everything wraps around in both directions")
    func repeatAll() throws {
        var order = try Self.order(startAt: 5, repeatMode: .all)
        let didContinue3 = order.finishTrack()
        #expect(didContinue3)
        #expect(order.current.id == 0)
        order.goBack()
        #expect(order.current.id == 5)
    }

    @Test("Repeating one song stays on it, skipping still moves on")
    func repeatOne() throws {
        var order = try Self.order(startAt: 1, repeatMode: .one)
        let didContinue4 = order.finishTrack()
        #expect(didContinue4)
        #expect(order.current.id == 1)
        let didSkip5 = order.skip()
        #expect(didSkip5)
        #expect(order.current.id == 2)
    }

    @Test("Shuffling keeps the current song, plays each once and can be undone")
    func shuffle() throws {
        var generator = SystemRandomNumberGenerator()
        var order = try Self.order(startAt: 3)
        order.setShuffled(true, using: &generator)
        #expect(order.current.id == 3)
        #expect(Set(order.entries.map(\.id)) == Set(0..<6))
        #expect(order.upcoming.count == 5)
        order.setShuffled(false, using: &generator)
        #expect(order.current.id == 3)
        #expect(order.entries.map(\.id) == Array(0..<6))
    }

    @Test("Jumps only to a song in the order")
    func jump() throws {
        var order = try Self.order()
        let didJump6 = order.jump(to: 2)
        #expect(didJump6)
        let didJump7 = order.jump(to: 9)
        #expect(!didJump7)
        #expect(order.current.id == 2)
    }

    @Test("Without a connection it goes on with the next song that is there")
    func skipToStored() throws {
        var order = try Self.order(startAt: 1)
        let didSkip = order.skip { ["t0", "t4"].contains($0.id) }
        #expect(didSkip)
        #expect(order.current.id == 4)
        let didSkipAgain = order.skip { $0.id == "t0" }
        #expect(!didSkipAgain)
        #expect(order.current.id == 4)
    }
}
