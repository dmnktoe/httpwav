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

    static let first = WaveTint(red: 0.933, green: 0.294, blue: 0.459)
    static let second = WaveTint(red: 0.980, green: 0.620, blue: 0.573)
}

struct WavePiece: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var radius: Double
    var angle = 0.0
    var strength = 1.0
    var tint = WaveTint.first
    var color = 0.0
    var album: Int?
    var artwork = 0.0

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
            album: settled > 0 ? other.album ?? album : album,
            artwork: blend(artwork, other.artwork)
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
