#if os(macOS)
import SwiftUI
import Tokens

public struct GlassCapsuleButtonStyle: ButtonStyle {
    let tint: Color?
    let hover: Color

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.appearsActive) private var appearsActive

    public init(tint: Color? = nil, hover: Color = .primary) {
        self.tint = tint
        self.hover = hover
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
            .padding(.horizontal, Spacing.m)
            .frame(height: Self.height)
            .contentShape(.capsule)
            .glassEffect(.regular.tint(isEnabled && appearsActive ? tint : nil), in: .capsule)
            .hoverFade(in: .capsule, color: hover, isPressed: configuration.isPressed)
    }

    private static let height: CGFloat = 28
}
#endif
