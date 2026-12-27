import Foundation

public nonisolated enum Easing {
    public static func approach(_ value: Float, _ target: Float, over seconds: Double, timeConstant: Double) -> Float {
        guard seconds > 0 else { return value }
        return value + (target - value) * Float(1 - exp(-seconds / timeConstant))
    }
}

public nonisolated struct TurntableMotor: Sendable, Equatable {
    public private(set) var angle: Float = 0
    public private(set) var speed: Float = 0

    public init() {}

    public mutating func advance(by seconds: Double, isRunning: Bool) {
        guard seconds > 0 else { return }
        speed = Easing.approach(
            speed, isRunning ? Self.playingSpeed : 0, over: seconds,
            timeConstant: isRunning ? Self.spinUp : Self.spinDown
        )
        angle = (angle + speed * Float(seconds)).truncatingRemainder(dividingBy: 2 * .pi)
    }

    public static let playingSpeed: Float = 100 / 3 / 60 * 2 * .pi
    private static let spinUp = 0.35
    private static let spinDown = 0.8
}

public nonisolated struct Tonearm: Sendable, Equatable {
    public enum Placement: Sendable, Equatable {
        case rest
        case groove(progress: Float)
    }

    public let pivot: SIMD2<Float>
    public let length: Float
    public let outerGroove: Float
    public let innerGroove: Float

    public init(pivot: SIMD2<Float>, length: Float, outerGroove: Float, innerGroove: Float) {
        self.pivot = pivot
        self.length = length
        self.outerGroove = outerGroove
        self.innerGroove = innerGroove
    }

    public static let standard = Tonearm(pivot: SIMD2(0.20, -0.10), length: 0.23, outerGroove: 0.140, innerGroove: 0.055)
    public static let restYaw: Float = 0

    public func yaw(at progress: Float) -> Float {
        let progress = min(max(progress, 0), 1)
        return centerYaw + swing(at: outerGroove + (innerGroove - outerGroove) * progress)
    }

    public func yaw(toward point: SIMD2<Float>) -> Float {
        let offset = point - pivot
        let yaw = atan2(offset.x, offset.y)
        return min(max(yaw, self.yaw(at: 1)), Self.restYaw)
    }

    public func placement(at yaw: Float) -> Placement {
        guard yaw <= self.yaw(at: 0) + Self.leadIn else { return .rest }
        let swing = min(max(yaw, self.yaw(at: 1)), self.yaw(at: 0)) - centerYaw
        let distance = (reach * reach + length * length - 2 * reach * length * cos(swing)).squareRoot()
        let progress = (outerGroove - distance) / (outerGroove - innerGroove)
        return .groove(progress: min(max(progress, 0), 1))
    }

    public func needle(at yaw: Float) -> SIMD2<Float> {
        pivot + SIMD2(sin(yaw), cos(yaw)) * length
    }

    private var reach: Float { (pivot.x * pivot.x + pivot.y * pivot.y).squareRoot() }
    private var centerYaw: Float { atan2(-pivot.x, -pivot.y) }

    private func swing(at distance: Float) -> Float {
        acos((reach * reach + length * length - distance * distance) / (2 * reach * length))
    }

    private static let leadIn: Float = 0.08
}
