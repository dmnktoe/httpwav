import Foundation
import Tokens

struct OnboardingLayout: Equatable, Sendable {
    let stage: CGRect
    let content: CGRect
    let isWide: Bool

    init(size: CGSize, isSigningIn: Bool, isOpening: Bool) {
        let isWide = size.width >= Self.wideMinimum && size.width > size.height * Self.wideRatio
        self.isWide = isWide
        let height = max(size.height - Self.barHeight, 0)

        if isWide {
            let width = min(size.width - 2 * Self.gutter, Self.contentMaximum)
            let left = (size.width - width) / 2
            let column = min(Self.columnMaximum, width * 0.44)
            content = CGRect(x: left, y: Self.barHeight, width: column, height: height)
            let stageLeft = left + column + Self.gutter
            let stage = CGRect(x: stageLeft, y: 0, width: max(left + width - stageLeft, 0), height: size.height)
            self.stage = isOpening ? CGRect(origin: .zero, size: size) : stage
        } else {
            let width = min(max(size.width - 2 * Self.margin, 0), Self.compactMaximum)
            let left = (size.width - width) / 2
            let stageHeight = isSigningIn
                ? (height < Self.shortHeight ? Self.smallRing : Self.ring)
                : height * 0.42
            let stage = CGRect(x: left, y: isSigningIn ? 0 : Self.barHeight, width: width, height: stageHeight)
            self.stage = isOpening ? CGRect(origin: .zero, size: size) : stage
            let top = max(stage.maxY, Self.barHeight)
            content = CGRect(x: left, y: top, width: width, height: max(size.height - top, 0))
        }
    }

    static let barHeight = 48.0
    private static let wideMinimum = 540.0
    private static let wideRatio = 1.15
    private static let gutter = Double(Spacing.xxl)
    private static let margin = Double(Spacing.xl)
    private static let contentMaximum = 1080.0
    private static let compactMaximum = 520.0
    private static let columnMaximum = 400.0
    private static let shortHeight = 520.0
    private static let ring = 156.0
    private static let smallRing = 72.0
}
