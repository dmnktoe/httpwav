import Foundation
import Tokens

public enum WaveFormation: CaseIterable, Sendable {
    case colon, wave, covers, sorted, gapless, endless, devices, ring, turning

    static let count = 40
    static let canvas = CGSize(width: 420, height: 300)
    static let ringRadius = 74.0

    var isWaveform: Bool { self == .wave || self == .gapless }

    func pieces(at time: TimeInterval) -> [WavePiece] {
        (0..<Self.count).map { piece($0, at: time) }
    }

    func piece(_ index: Int, at time: TimeInterval) -> WavePiece {
        switch self {
        case .colon: Self.colon(index)
        case .wave: Self.wave(index, at: time)
        case .covers: Self.cover(index, at: time)
        case .sorted: Self.sorted(index, at: time)
        case .gapless: Self.gapless(index, at: time)
        case .endless: Self.endless(index, at: time)
        case .devices: Self.device(index, at: time)
        case .ring: Self.spoke(index, length: 20 + 5 * sin(Double(index) * 0.47 + time * 1.6), strength: 1)
        case .turning: Self.turning(index, at: time)
        }
    }

    // MARK: - Colon

    private static func colon(_ index: Int) -> WavePiece {
        let side = 54.0
        let offset = index.isMultiple(of: 2) ? -33.0 : 33.0
        return WavePiece(x: center.x, y: center.y + offset, width: side, height: side, radius: side / 2)
    }

    // MARK: - Waveforms

    private static func bar(_ index: Int, height: Double) -> WavePiece {
        let pitch = canvas.width / Double(count)
        return WavePiece(
            x: pitch * (Double(index) + 0.5), y: center.y,
            width: barWidth, height: max(height, barWidth), radius: barWidth / 2
        )
    }

    private static func wave(_ index: Int, at time: TimeInterval) -> WavePiece {
        let place = Double(index)
        let envelope = pow(sin(.pi * (place + 0.5) / Double(count)), 1.3)
        let swell = 0.52 + 0.3 * sin(place * 0.62 - time * 2.2) + 0.18 * sin(place * 0.27 + time * 1.4)
        return bar(index, height: 10 + 210 * envelope * swell)
    }

    private static func gapless(_ index: Int, at time: TimeInterval) -> WavePiece {
        let place = Double(index)
        let half = Double(count) / 2
        let sound = 0.56 + 0.26 * sin(place * 1.9) * cos(place * 0.73) + 0.18 * sin(place * 0.41 + 0.8)
        let fade = min(1, min(place + 1, Double(count) - place) / 5)
        var piece = bar(index, height: 18 + 150 * sound * fade)
        let run = Double(count) + 10
        let head = (time * 7 + half + 4).truncatingRemainder(dividingBy: run)
        let played = min(max(head - place, 0), 1)
        let glow = exp(-pow((place - head) / 1.6, 2))
        let ending = min(max((head - Double(count) - 4) / 6, 0), 1)
        piece.height *= 1 + 0.22 * glow
        piece.strength = 0.26 + 0.74 * played * (1 - ending)
        piece.tint = WaveTint.first.mixed(with: WaveTint.second, by: min(max((place - half + 3) / 5, 0), 1))
        piece.color = 1
        return piece
    }

    // MARK: - Covers

    private static func album(of index: Int) -> Int { index % DemoAlbum.all.count }

    private static func isSpare(_ index: Int) -> Bool { index >= DemoAlbum.all.count }

    private static func tile(_ index: Int, x: Double, y: Double, side: Double, radius: Double) -> WavePiece {
        WavePiece(
            x: x, y: y, width: side, height: side, radius: radius, color: 1, album: album(of: index), artwork: 1
        )
    }

    private static func cover(_ index: Int, at time: TimeInterval) -> WavePiece {
        let columns = 7
        let pitch = 60.0
        let column = Double(album(of: index) % columns)
        let row = Double(album(of: index) / columns)
        let sweep = (time * 5).truncatingRemainder(dividingBy: 20) - 3
        let lift = exp(-pow((column + row - sweep) / 1.3, 2))
        var piece = tile(
            index, x: center.x + (column - 3) * pitch, y: center.y + (row - 1.5) * pitch - 4 * lift,
            side: 52, radius: Radius.tile
        ).scaled(by: 1 + 0.08 * lift)
        piece.strength = isSpare(index) ? 0 : 1
        return piece
    }

    static let shelfTime = 1.6

    static func shelf(at time: TimeInterval) -> (index: Int, strength: Double) {
        let turn = (time / shelfTime + 1.5).truncatingRemainder(dividingBy: Double(DemoAlbum.shelves.count))
        let index = Int(turn)
        let share = turn - Double(index)
        return (index, min(1, min(share, 1 - share) / 0.16))
    }

    private static func sorted(_ index: Int, at time: TimeInterval) -> WavePiece {
        let shelves = DemoAlbum.shelves
        let album = album(of: index)
        let shelf = shelves.firstIndex { $0.albums.contains(album) } ?? 0
        let row = Double(shelves[shelf].albums.firstIndex(of: album) ?? 0)
        let current = self.shelf(at: time)
        let chosen = current.index == shelf ? current.strength : 0
        var piece = tile(
            index, x: center.x + (Double(shelf) - Double(shelves.count - 1) / 2) * 41.5, y: 272 - row * 41.5 - 5 * chosen,
            side: 37, radius: Radius.thumbnail
        ).scaled(by: 1 + 0.06 * chosen)
        piece.strength = isSpare(index) ? 0 : 0.28 + 0.72 * chosen
        return piece
    }

    // MARK: - Endless

    private static let loop = DemoAlbum.shelves.flatMap(\.albums)

    private static func endless(_ index: Int, at time: TimeInterval) -> WavePiece {
        let place = Double(loop.firstIndex(of: album(of: index)) ?? 0) / Double(loop.count)
        let turn = 2 * Double.pi * (place + time * 0.03)
        let beat = (time * 0.3).truncatingRemainder(dividingBy: 1)
        let gap = abs(place - beat)
        let lift = exp(-pow(min(gap, 1 - gap) / 0.05, 2))
        var piece = tile(
            index, x: center.x + 184 * sin(turn), y: center.y + 92 * sin(2 * turn), side: 27, radius: Radius.thumbnail
        ).scaled(by: 1 + 0.35 * lift)
        piece.strength = isSpare(index) ? 0 : 1
        return piece
    }

    // MARK: - Devices

    struct Outline: Equatable, Sendable {
        let frame: CGRect
        let radius: Double
        let isFilled: Bool
    }

    private struct Screen {
        let tiles: Range<Int>
        let columns: Int
        let side: Double
        let pitch: Double
        let origin: CGPoint
        let radius: Double
    }

    private static let mac = CGRect(x: 18, y: 72, width: 214, height: 144)
    private static let phone = CGRect(x: 250, y: 56, width: 86, height: 172)
    private static let watch = CGRect(x: 352, y: 154, width: 60, height: 74)

    private static let screens = [
        Screen(tiles: 0..<24, columns: 6, side: 26, pitch: 32, origin: CGPoint(x: mac.midX - 80, y: mac.midY - 48), radius: Radius.thumbnail),
        Screen(tiles: 28..<40, columns: 3, side: 19, pitch: 24, origin: CGPoint(x: phone.midX - 24, y: phone.minY + 38), radius: Radius.thumbnail * 0.75),
        Screen(tiles: 24..<28, columns: 2, side: 19, pitch: 23, origin: CGPoint(x: watch.midX - 11.5, y: watch.midY - 11.5), radius: Radius.thumbnail * 0.75),
    ]

    static let outlines = [
        Outline(frame: mac, radius: 14, isFilled: false),
        Outline(frame: CGRect(x: 6, y: 220, width: 238, height: 8), radius: 4, isFilled: true),
        Outline(frame: phone, radius: 20, isFilled: false),
        Outline(frame: CGRect(x: phone.midX - 11, y: phone.minY + 9, width: 22, height: 6), radius: 3, isFilled: true),
        Outline(frame: CGRect(x: phone.minX + 10, y: phone.maxY - 30, width: 66, height: 18), radius: 9, isFilled: true),
        Outline(frame: watch, radius: 19, isFilled: false),
        Outline(frame: CGRect(x: watch.maxX + 1, y: watch.minY + 20, width: 4, height: 14), radius: 2, isFilled: true),
    ]

    private static func device(_ index: Int, at time: TimeInterval) -> WavePiece {
        let screen = screens.first { $0.tiles.contains(index) } ?? screens[0]
        let place = index - screen.tiles.lowerBound
        let x = screen.origin.x + Double(place % screen.columns) * screen.pitch
        let sweep = (time * 150).truncatingRemainder(dividingBy: canvas.width + 160) - 60
        let lift = exp(-pow((x - sweep) / 30, 2))
        return tile(
            index,
            x: x,
            y: screen.origin.y + Double(place / screen.columns) * screen.pitch,
            side: screen.side, radius: screen.radius
        ).scaled(by: 1 + 0.18 * lift)
    }

    // MARK: - Ring

    private static func spoke(_ index: Int, length: Double, strength: Double) -> WavePiece {
        let turn = 2 * Double.pi * Double(index) / Double(count) - .pi / 2
        let reach = ringRadius + length / 2
        var angle = turn + .pi / 2
        if angle > .pi / 2 { angle -= .pi }
        if angle > .pi / 2 { angle -= .pi }
        return WavePiece(
            x: center.x + cos(turn) * reach, y: center.y + sin(turn) * reach,
            width: barWidth, height: length, radius: barWidth / 2, angle: angle, strength: strength
        )
    }

    private static func turning(_ index: Int, at time: TimeInterval) -> WavePiece {
        let head = (time * 0.9).truncatingRemainder(dividingBy: 1)
        var behind = head - Double(index) / Double(count)
        if behind < 0 { behind += 1 }
        let trail = pow(1 - behind, 2.4)
        return spoke(index, length: 16 + 32 * trail, strength: 0.22 + 0.78 * trail)
    }

    private static let barWidth = 6.6
    private static let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
}
