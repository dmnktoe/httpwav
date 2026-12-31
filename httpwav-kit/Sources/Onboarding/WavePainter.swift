import SwiftUI
import Tokens

struct WavePainter {
    let pieces: [WavePiece]
    let time: TimeInterval
    let covers: [CGImage]
    let share: (WaveFormation) -> Double

    func draw(in context: inout GraphicsContext, size: CGSize) {
        let scale = Self.scale(in: size)
        context.translateBy(
            x: (size.width - WaveFormation.canvas.width * scale) / 2,
            y: (size.height - WaveFormation.canvas.height * scale) / 2
        )
        context.scaleBy(x: scale, y: scale)
        let outline = share(.devices)
        if outline > 0 { drawOutlines(strength: outline, in: context) }
        for piece in pieces where piece.strength > 0 {
            draw(piece, in: context)
        }
        drawGenre(strength: share(.sorted), in: context)
        drawSongs(strength: share(.gapless), in: context)
    }

    static func scale(in size: CGSize) -> CGFloat {
        min(size.width / WaveFormation.canvas.width, size.height / WaveFormation.canvas.height)
    }

    static func canvasPoint(_ point: CGPoint, in size: CGSize) -> CGPoint {
        let scale = max(Self.scale(in: size), 0.001)
        return CGPoint(
            x: (point.x - size.width / 2) / scale + WaveFormation.canvas.width / 2,
            y: (point.y - size.height / 2) / scale + WaveFormation.canvas.height / 2
        )
    }

    private func drawOutlines(strength: Double, in context: GraphicsContext) {
        for item in WaveFormation.outlines {
            let path = Path(roundedRect: item.frame, cornerRadius: item.radius, style: .continuous)
            if item.isFilled {
                context.fill(path, with: .color(.primary.opacity(FillOpacity.selectedHover * strength)))
            } else {
                context.stroke(path, with: .color(.primary.opacity(FillOpacity.selectedPressed * strength)), lineWidth: Self.strokeWidth)
            }
        }
    }

    private func draw(_ piece: WavePiece, in context: GraphicsContext) {
        var context = context
        context.translateBy(x: piece.x, y: piece.y)
        context.rotate(by: .radians(piece.angle))
        context.opacity = piece.strength
        let rect = CGRect(x: -piece.width / 2, y: -piece.height / 2, width: piece.width, height: piece.height)
        let radius = min(piece.radius, piece.width / 2, piece.height / 2)
        let path = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        if piece.color < 1 {
            context.fill(path, with: .linearGradient(
                Gradient(colors: [.primary.opacity(Self.sheen), .primary]),
                startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)
            ))
        }
        guard piece.color > 0 else { return }
        context.opacity = piece.strength * piece.color * (piece.artwork < 1 || covers.isEmpty ? 1 : 0)
        context.fill(path, with: .linearGradient(
            Gradient(colors: [color(piece.tint, lift: 0.25), color(piece.tint, lift: -0.12)]),
            startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
        ))
        guard let album = piece.album, covers.indices.contains(album), piece.artwork > 0 else { return }
        context.opacity = piece.strength * piece.color * piece.artwork
        var clipped = context
        clipped.clip(to: path)
        let side = max(rect.width, rect.height)
        clipped.draw(
            Image(decorative: covers[album], scale: 1),
            in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        )
        context.stroke(path, with: .color(.primary.opacity(FillOpacity.pressed)), lineWidth: Stroke.hairline)
    }

    private func drawGenre(strength: Double, in context: GraphicsContext) {
        guard strength > 0 else { return }
        let shelf = WaveFormation.shelf(at: time)
        var context = context
        context.opacity = strength * shelf.strength
        context.draw(
            Text(verbatim: DemoAlbum.shelves[shelf.index].genre)
                .font(.system(size: TextSize.figure, weight: .bold))
                .foregroundStyle(.primary),
            at: CGPoint(x: WaveFormation.canvas.width - Spacing.s, y: Spacing.xxl), anchor: .topTrailing
        )
    }

    private func drawSongs(strength: Double, in context: GraphicsContext) {
        guard strength > 0 else { return }
        for (index, song) in DemoAlbum.songs.enumerated() {
            var context = context
            context.opacity = strength
            context.draw(
                Text(verbatim: song)
                    .font(.system(size: Self.songSize, weight: .semibold))
                    .foregroundStyle(.secondary),
                at: CGPoint(x: WaveFormation.canvas.width * (0.25 + 0.5 * CGFloat(index)), y: WaveFormation.canvas.height - Spacing.xl)
            )
        }
    }

    private func color(_ tint: WaveTint, lift: Double) -> Color {
        func lifted(_ value: Double) -> Double { lift > 0 ? value + (1 - value) * lift : value * (1 + lift) }
        return Color(red: lifted(tint.red), green: lifted(tint.green), blue: lifted(tint.blue))
    }

    private static let sheen = 0.62
    private static let songSize: CGFloat = 17
    private static let strokeWidth: CGFloat = 2.5
}
