import SwiftUI

struct OpeningShape: Shape {
    var opening: CGFloat

    var animatableData: CGFloat {
        get { opening }
        set { opening = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -Self.overhang, dy: -Self.overhang))
        let radius = Self.reach(in: rect.size) * opening
        path.addEllipse(in: CGRect(x: rect.midX - radius, y: rect.midY - radius, width: radius * 2, height: radius * 2))
        return path
    }

    static func reach(in size: CGSize) -> CGFloat {
        hypot(size.width, size.height) / 2 + overhang
    }

    static func stageScale(in size: CGSize, opening: CGFloat) -> CGFloat {
        let ring = CGFloat(WaveFormation.ringRadius) * max(WavePainter.scale(in: size), 0.001)
        return 1 + (reach(in: size) / ring - 1) * opening
    }

    private static let overhang: CGFloat = 200
}
