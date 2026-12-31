import Foundation
@testable import Onboarding
import Testing

@Suite("Onboarding wave")
struct WaveTests {
    private static let moments = stride(from: 0.0, through: 12, by: 0.37).map { 800_000_000 + $0 }

    @Test("Every formation places every piece inside the canvas", arguments: WaveFormation.allCases)
    func staysInside(formation: WaveFormation) {
        let canvas = CGRect(origin: .zero, size: WaveFormation.canvas).insetBy(dx: -4, dy: -4)
        for moment in Self.moments {
            let pieces = formation.pieces(at: moment)
            #expect(pieces.count == WaveFormation.count)
            #expect(pieces.allSatisfy { canvas.contains(CGPoint(x: $0.x, y: $0.y)) })
            #expect(pieces.allSatisfy { $0.width > 0 && $0.height > 0 && $0.height <= WaveFormation.canvas.height })
            #expect(pieces.allSatisfy { (0...1).contains($0.strength) })
        }
    }

    @Test("Tiles on the devices stay inside their screens and repeat the same albums")
    func devices() {
        let pieces = WaveFormation.devices.pieces(at: 0)
        let screens = WaveFormation.outlines.filter { !$0.isFilled }.map(\.frame)
        #expect(screens.count == 3)
        for piece in pieces {
            let frame = CGRect(
                x: piece.x - piece.width / 2, y: piece.y - piece.height / 2, width: piece.width, height: piece.height
            )
            #expect(screens.contains { $0.contains(frame) })
        }
        #expect(pieces[0].tint == pieces[24].tint)
        #expect(pieces[1].tint == pieces[37].tint)
    }

    @Test("The rules put every cover on the shelf of its colour, one above the other")
    func sorted() {
        let pieces = WaveFormation.sorted.pieces(at: 0)
        let shelves = Dictionary(grouping: pieces) { ($0.x * 10).rounded() }
        #expect(shelves.count == WaveTint.covers.count)
        for shelf in shelves.values {
            #expect(shelf.allSatisfy { $0.tint == shelf[0].tint })
            #expect(Set(shelf.map { $0.y.rounded() }).count == shelf.count)
        }
        #expect(WaveFormation.covers.pieces(at: 0).map(\.tint) == pieces.map(\.tint))
    }

    @Test("A move starts where the pieces are and ends in the new formation")
    func move() {
        var motion = WaveMotion(.wave)
        let before = motion.pieces(at: 100)
        motion.move(to: .covers, at: 100)
        #expect(motion.pieces(at: 100) == before)
        #expect(motion.pieces(at: 103) == WaveFormation.covers.pieces(at: 103))
    }

    @Test("A move in the middle of another one doesn’t jump")
    func interruptedMove() {
        var motion = WaveMotion(.wave)
        motion.move(to: .devices, at: 100)
        let before = motion.pieces(at: 100.3)
        let outline = motion.outline(at: 100.4)
        motion.move(to: .ring, at: 100.3)
        #expect(motion.pieces(at: 100.3) == before)
        #expect(outline > 0)
        #expect(motion.outline(at: 101) == 0)
    }

    @Test("A delayed move waits")
    func delayedMove() {
        var motion = WaveMotion(.colon)
        motion.move(to: .wave, at: 100, after: 0.7)
        #expect(motion.pieces(at: 100.6) == WaveFormation.colon.pieces(at: 0))
        #expect(motion.pieces(at: 104) == WaveFormation.wave.pieces(at: 104))
    }

    @Test("The bars rise under a finger and sink after it")
    func touch() {
        let motion = WaveMotion(.wave)
        let resting = motion.pieces(at: 10)
        var touch = WaveTouch(point: CGPoint(x: 210, y: 150), began: 9)
        #expect(motion.pieces(at: 10, touch: touch)[20].height > resting[20].height + 60)
        #expect(abs(motion.pieces(at: 10, touch: touch)[0].height - resting[0].height) < 1)
        touch.ended = 9.2
        #expect(motion.pieces(at: 10, touch: touch) == resting)
    }
}

@Suite("Onboarding layout")
struct OnboardingLayoutTests {
    private static let sizes = [
        CGSize(width: 320, height: 548), CGSize(width: 393, height: 759), CGSize(width: 393, height: 420),
        CGSize(width: 734, height: 372), CGSize(width: 820, height: 1136), CGSize(width: 1180, height: 776),
        CGSize(width: 960, height: 480), CGSize(width: 1120, height: 720), CGSize(width: 2560, height: 1340),
    ]

    @Test("Stage and text stay on the screen and apart", arguments: sizes, [false, true])
    func fits(size: CGSize, isSigningIn: Bool) {
        let layout = OnboardingLayout(size: size, isSigningIn: isSigningIn, isOpening: false)
        let screen = CGRect(origin: .zero, size: size)
        #expect(screen.contains(layout.stage))
        #expect(screen.contains(layout.content))
        #expect(layout.stage.intersection(layout.content).isEmpty)
        #expect(layout.content.width >= 270)
        #expect(layout.content.height >= 200)
    }

    @Test("The stage moves to the middle to open the app", arguments: sizes)
    func opening(size: CGSize) {
        let layout = OnboardingLayout(size: size, isSigningIn: true, isOpening: true)
        #expect(layout.stage == CGRect(origin: .zero, size: size))
    }
}
