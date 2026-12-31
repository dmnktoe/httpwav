import Foundation

struct WaveTint: Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    func mixed(with other: WaveTint, by share: Double) -> WaveTint {
        WaveTint(
            red: red + (other.red - red) * share,
            green: green + (other.green - green) * share,
            blue: blue + (other.blue - blue) * share
        )
    }

    static let covers = [
        WaveTint(red: 0.96, green: 0.36, blue: 0.29),
        WaveTint(red: 0.18, green: 0.42, blue: 0.91),
        WaveTint(red: 0.98, green: 0.70, blue: 0.19),
        WaveTint(red: 0.13, green: 0.62, blue: 0.55),
        WaveTint(red: 0.55, green: 0.33, blue: 0.86),
        WaveTint(red: 0.93, green: 0.42, blue: 0.63),
        WaveTint(red: 0.22, green: 0.26, blue: 0.42),
    ]
}

struct WavePiece: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var radius: Double
    var angle = 0.0
    var strength = 1.0
    var tint = WaveTint.covers[0]
    var color = 0.0
    var print = 0.0

    func mixed(with other: WavePiece, by share: Double) -> WavePiece {
        guard share != 1 else { return other }
        func mix(_ from: Double, _ to: Double) -> Double { from + (to - from) * share }
        let settled = min(max(share, 0), 1)
        func blend(_ from: Double, _ to: Double) -> Double { from + (to - from) * settled }
        return WavePiece(
            x: mix(x, other.x),
            y: mix(y, other.y),
            width: max(mix(width, other.width), 1),
            height: max(mix(height, other.height), 1),
            radius: max(blend(radius, other.radius), 0),
            angle: mix(angle, other.angle),
            strength: blend(strength, other.strength),
            tint: tint.mixed(with: other.tint, by: settled),
            color: blend(color, other.color),
            print: blend(print, other.print)
        )
    }

    func scaled(by factor: Double) -> WavePiece {
        var piece = self
        piece.width *= factor
        piece.height *= factor
        piece.radius *= factor
        return piece
    }
}
