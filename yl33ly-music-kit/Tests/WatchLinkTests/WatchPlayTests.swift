import Foundation
import Testing
import WatchLink

@Suite("Plays on the watch")
struct WatchPlayTests {
    private static let start = Date(timeIntervalSinceReferenceDate: 9_000)

    private static func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test("A song counts once after half of it, with the time it started")
    func countsOnce() {
        var listen = WatchListen(trackID: "1", duration: 200)
        let atStart = listen.update(isPlaying: true, at: Self.start)
        let early = listen.update(isPlaying: true, at: Self.after(99))
        let half = listen.update(isPlaying: true, at: Self.after(100))
        let end = listen.update(isPlaying: false, at: Self.after(200))
        #expect(atStart == nil)
        #expect(early == nil)
        #expect(half == Self.start)
        #expect(end == nil)
    }

    @Test("Pauses don't count as listening")
    func ignoresPauses() {
        var listen = WatchListen(trackID: "1", duration: 200)
        _ = listen.update(isPlaying: true, at: Self.start)
        _ = listen.update(isPlaying: false, at: Self.after(60))
        let resumed = listen.update(isPlaying: true, at: Self.after(500))
        let done = listen.update(isPlaying: false, at: Self.after(540))
        #expect(resumed == nil)
        #expect(done == Self.start)
    }

    @Test("A long song counts after four minutes")
    func longSong() {
        var listen = WatchListen(trackID: "1", duration: 3_600)
        _ = listen.update(isPlaying: true, at: Self.start)
        let counted = listen.update(isPlaying: false, at: Self.after(240))
        #expect(counted == Self.start)
    }

    @Test("A play survives the trip to the iPhone")
    func wire() throws {
        let play = WatchPlay(serverID: "s", trackID: "t", playedAt: Self.start)
        let userInfo = try #require(WatchWire.userInfo(for: play))
        #expect(WatchWire.play(in: userInfo) == play)
        #expect(WatchWire.play(in: [:]) == nil)
    }
}
