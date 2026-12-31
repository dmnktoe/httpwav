import Foundation

struct WaveTouch: Equatable, Sendable {
    var point: CGPoint
    let began: TimeInterval
    var ended: TimeInterval?

    func strength(at time: TimeInterval) -> Double {
        let rise = Self.eased((time - began) / 0.18)
        guard let ended else { return rise }
        return rise * (1 - Self.eased((time - ended) / 0.6))
    }

    private static func eased(_ share: Double) -> Double {
        let share = min(max(share, 0), 1)
        return share * share * (3 - 2 * share)
    }
}

struct WaveMotion: Equatable, Sendable {
    private(set) var formation: WaveFormation
    private var origin: [WavePiece]
    private var originOutline: Double
    private var start: TimeInterval

    init(_ formation: WaveFormation) {
        self.formation = formation
        origin = formation.pieces(at: 0)
        originOutline = formation == .devices ? 1 : 0
        start = -.infinity
    }

    mutating func move(to next: WaveFormation, at time: TimeInterval, after delay: TimeInterval = 0) {
        guard next != formation else { return }
        let pieces = pieces(at: time)
        let outline = outline(at: time)
        origin = pieces
        originOutline = outline
        formation = next
        start = time + delay
    }

    func pieces(at time: TimeInterval, touch: WaveTouch? = nil) -> [WavePiece] {
        let pull = touch?.strength(at: time) ?? 0
        return formation.pieces(at: time).enumerated().map { index, target in
            let age = time - start - Self.stagger * Double(index) / Double(WaveFormation.count)
            let piece = origin[index].mixed(with: target, by: Self.spring(age))
            guard pull > 0, let touch else { return piece }
            return pulled(piece, by: touch.point, strength: pull)
        }
    }

    func outline(at time: TimeInterval) -> Double {
        let target = formation == .devices ? 1.0 : 0.0
        let delay = formation == .devices ? 0.3 : 0
        let share = min(max((time - start - delay) / 0.45, 0), 1)
        return originOutline + (target - originOutline) * share
    }

    private func pulled(_ piece: WavePiece, by point: CGPoint, strength: Double) -> WavePiece {
        var piece = piece
        if formation.isWaveform {
            let nearness = exp(-pow((piece.x - point.x) / 34, 2)) * strength
            piece.height += 90 * nearness
            return piece
        }
        let distance = hypot(piece.x - point.x, piece.y - point.y)
        return piece.scaled(by: 1 + 0.28 * exp(-pow(distance / 46, 2)) * strength)
    }

    static func spring(_ age: TimeInterval) -> Double {
        guard age > 0 else { return 0 }
        guard age < settled else { return 1 }
        let speed = 9.0
        let damping = 0.72
        let turn = speed * (1 - damping * damping).squareRoot()
        return 1 - exp(-damping * speed * age) * (cos(turn * age) + damping * speed / turn * sin(turn * age))
    }

    static let stagger = 0.28
    private static let settled = 2.0
}
