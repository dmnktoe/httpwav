import SwiftUI

public enum HeadlineText {
    public static func font(size: CGFloat) -> Font { .system(size: size, weight: .bold) }

    public static func tracking(size: CGFloat) -> CGFloat { size * tightening }

    private static let tightening: CGFloat = -0.032
}

extension View {
    public func headlineText(size: CGFloat) -> some View {
        font(HeadlineText.font(size: size))
            .tracking(HeadlineText.tracking(size: size))
    }
}
