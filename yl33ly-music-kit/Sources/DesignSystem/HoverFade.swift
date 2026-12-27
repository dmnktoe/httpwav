#if os(macOS)
import SwiftUI
import Tokens

extension View {
    public func hoverFade(in shape: some Shape, color: Color = .primary, isPressed: Bool = false) -> some View {
        modifier(HoverFade(shape: shape, color: color, isPressed: isPressed))
    }
}

private struct HoverFade<Outline: Shape>: ViewModifier {
    let shape: Outline
    let color: Color
    let isPressed: Bool

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    private var opacity: Double {
        guard isEnabled else { return 0 }
        if isPressed { return FillOpacity.pressed }
        return isHovered ? FillOpacity.hover : 0
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                shape
                    .fill(color)
                    .opacity(opacity)
                    .allowsHitTesting(false)
            }
            .animation(Motion.hover, value: opacity)
            .onHover { isHovered = $0 }
            .pointerStyle(isEnabled ? .link : .default)
    }
}
#endif
