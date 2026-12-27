import SwiftUI
import Tokens

public enum PlayButtonTint: String, CaseIterable, Sendable {
    case automatic
    case cover
    case blue
    case neutral

    public var fill: Color {
        self == .blue ? Palette.control : Palette.accent
    }

    public var ink: Color {
        self == .blue ? .white : Palette.onAccent
    }
}

extension EnvironmentValues {
    @Entry public var playButtonTint = PlayButtonTint.automatic
}
