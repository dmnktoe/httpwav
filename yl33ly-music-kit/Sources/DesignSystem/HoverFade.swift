#if os(macOS)
import SwiftUI
import Tokens

extension View {
    public func hoverFade(in shape: some Shape, color: Color = .primary) -> some View {
        modifier(HoverFade(shape: shape, color: color))
    }
}

private struct HoverFade<Outline: Shape>: ViewModifier {
    let shape: Outline
    let color: Color

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay {
                shape
                    .fill(color)
                    .opacity(isHovered && isEnabled ? FillOpacity.hover : 0)
                    .allowsHitTesting(false)
            }
            .animation(Motion.hover, value: isHovered)
            .onHover { isHovered = $0 }
    }
}
#endif
