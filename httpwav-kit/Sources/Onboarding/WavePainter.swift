import SwiftUI

struct WavePainter {
    let pieces: [WavePiece]
    let outline: Double

    func draw(in context: inout GraphicsContext, size: CGSize) {
        let scale = Self.scale(in: size)
        context.translateBy(
            x: (size.width - WaveFormation.canvas.width * scale) / 2,
            y: (size.height - WaveFormation.canvas.height * scale) / 2
        )
        context.scaleBy(x: scale, y: scale)
        if outline > 0 { drawOutlines(in: context) }
        for (index, piece) in pieces.enumerated() {
            draw(piece, motif: index % Self.motifs, in: context)
        }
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

    private func drawOutlines(in context: GraphicsContext) {
        for item in WaveFormation.outlines {
            let path = Path(roundedRect: item.frame, cornerRadius: item.radius, style: .continuous)
            if item.isFilled {
                context.fill(path, with: .color(.primary.opacity(Self.fillStrength * outline)))
            } else {
                context.stroke(path, with: .color(.primary.opacity(Self.strokeStrength * outline)), lineWidth: Self.strokeWidth)
            }
        }
    }

    private func draw(_ piece: WavePiece, motif: Int, in context: GraphicsContext) {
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
        context.opacity = piece.strength * piece.color
        context.fill(path, with: .linearGradient(
            Gradient(colors: [color(piece.tint, lift: 0.25), color(piece.tint, lift: -0.12)]),
            startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
        ))
        guard piece.print > 0 else { return }
        context.opacity = piece.strength * piece.color * piece.print * Self.printStrength
        context.clip(to: path)
        drawMotif(motif, in: rect, context: context)
    }

    private func drawMotif(_ motif: Int, in rect: CGRect, context: GraphicsContext) {
        let width = rect.width
        let height = rect.height
        switch motif {
        case 0:
            context.fill(circle(x: 0, y: height * 0.1, radius: width * 0.27), with: .color(.white))
        case 1:
            context.fill(circle(x: rect.maxX, y: rect.maxY, radius: width * 0.62), with: .color(.white))
        case 2:
            for line in 0..<3 {
                let stripe = CGRect(x: rect.minX, y: height * (0.2 * CGFloat(line) - 0.22), width: width, height: height * 0.09)
                context.fill(Path(stripe), with: .color(.white))
            }
        case 3:
            context.stroke(circle(x: 0, y: 0, radius: width * 0.24), with: .color(.white), lineWidth: width * 0.1)
        default:
            var hill = Path()
            hill.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            hill.addLine(to: CGPoint(x: width * 0.05, y: height * -0.15))
            hill.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            hill.closeSubpath()
            context.fill(hill, with: .color(.white))
        }
    }

    private func circle(x: CGFloat, y: CGFloat, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func color(_ tint: WaveTint, lift: Double) -> Color {
        func lifted(_ value: Double) -> Double { lift > 0 ? value + (1 - value) * lift : value * (1 + lift) }
        return Color(red: lifted(tint.red), green: lifted(tint.green), blue: lifted(tint.blue))
    }

    private static let motifs = 5
    private static let sheen = 0.62
    private static let printStrength = 0.42
    private static let fillStrength = 0.22
    private static let strokeStrength = 0.3
    private static let strokeWidth: CGFloat = 2.5
}
