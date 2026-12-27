import Foundation
import Testing
@testable import yl33lyMusicCore

@Suite("Turntable")
struct TurntableTests {
    private let arm = Tonearm.standard

    private func distanceFromCenter(_ yaw: Float) -> Float {
        let needle = arm.needle(at: yaw)
        return (needle.x * needle.x + needle.y * needle.y).squareRoot()
    }

    @Test("The needle travels from the outer to the inner groove")
    func needleFollowsProgress() {
        #expect(abs(distanceFromCenter(arm.yaw(at: 0)) - arm.outerGroove) < 0.0005)
        #expect(abs(distanceFromCenter(arm.yaw(at: 1)) - arm.innerGroove) < 0.0005)
        #expect(distanceFromCenter(arm.yaw(at: 0.5)) < arm.outerGroove)
    }

    @Test("Placing the needle returns the progress it was drawn at", arguments: [Float(0), 0.25, 0.5, 0.75, 1])
    func placementInvertsYaw(progress: Float) {
        guard case .groove(let found) = arm.placement(at: arm.yaw(at: progress)) else {
            Issue.record("The needle is off the record")
            return
        }
        #expect(abs(found - progress) < 0.005)
    }

    @Test("The rest is off the record")
    func rest() {
        #expect(arm.placement(at: Tonearm.restYaw) == .rest)
        #expect(distanceFromCenter(Tonearm.restYaw) > arm.outerGroove)
    }

    @Test("A drag stays between the rest and the inner groove")
    func dragIsClamped() {
        #expect(arm.yaw(toward: SIMD2(1, 0.3)) == Tonearm.restYaw)
        #expect(arm.yaw(toward: SIMD2(-1, -0.1)) == arm.yaw(at: 1))
    }

    @Test("The motor reaches 33⅓ rpm and comes to a stop")
    func motor() {
        var motor = TurntableMotor()
        for _ in 0..<900 { motor.advance(by: 1.0 / 90, isRunning: true) }
        #expect(abs(motor.speed - TurntableMotor.playingSpeed) < 0.001)
        #expect(motor.angle >= 0 && motor.angle < 2 * .pi)
        for _ in 0..<900 { motor.advance(by: 1.0 / 90, isRunning: false) }
        #expect(motor.speed < 0.001)
    }
}
