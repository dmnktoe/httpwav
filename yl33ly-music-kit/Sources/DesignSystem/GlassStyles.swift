import SwiftUI

extension View {
    func glassButton() -> some View {
        #if os(visionOS)
        buttonStyle(.bordered)
        #else
        buttonStyle(.glass)
        #endif
    }

    func prominentGlassButton() -> some View {
        #if os(visionOS)
        buttonStyle(.borderedProminent)
        #else
        buttonStyle(.glassProminent)
        #endif
    }

    func controlGlass() -> some View {
        #if os(visionOS)
        glassBackgroundEffect(in: .circle)
        #else
        glassEffect(.regular.interactive(), in: .circle)
        #endif
    }

    func coverControlGlass() -> some View {
        #if os(visionOS)
        glassBackgroundEffect(in: .circle)
        #else
        glassEffect(CoverPlayButton.glass.interactive(), in: .circle)
        #endif
    }

    func clearGlass(shade: Color, in shape: RoundedRectangle) -> some View {
        #if os(visionOS)
        background(shade, in: shape)
        #else
        glassEffect(.clear.tint(shade), in: shape)
        #endif
    }
}
