import SwiftUI

extension View {
    public func skeletonShimmer(isActive: Bool = true) -> some View {
        modifier(SkeletonShimmer(isActive: isActive))
    }
}

struct SkeletonShimmer: ViewModifier {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isActive {
            content.mask {
                if reduceMotion {
                    Color.black.opacity(Self.restingOpacity)
                } else {
                    TimelineView(.animation) { context in
                        let cycle = context.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: Self.period) / Self.period
                        GeometryReader { proxy in
                            LinearGradient(
                                stops: Self.band,
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: proxy.size.width * Self.sweep, height: proxy.size.height)
                            .offset(x: proxy.size.width * (cycle * (Self.sweep - 1) - (Self.sweep - 1)))
                        }
                    }
                }
            }
        } else {
            content
        }
    }

    private static let restingOpacity = 0.45
    private static let bandReach = 0.16
    private static let bandSteps = 12
    private static let band = (0...bandSteps).map { step in
        let position = Double(step) / Double(bandSteps)
        let strength = (1 - cos(position * 2 * .pi)) / 2
        return Gradient.Stop(
            color: .black.opacity(restingOpacity + (1 - restingOpacity) * strength),
            location: 0.5 + (position * 2 - 1) * bandReach
        )
    }
    private static let sweep: CGFloat = 3
    private static let period: TimeInterval = 1.6
}
