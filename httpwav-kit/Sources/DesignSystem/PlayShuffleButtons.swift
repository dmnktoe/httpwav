import Tokens
import SwiftUI

public struct PlayShuffleButtons: View {
    public enum Emphasis: Sendable {
        case accent
        case neutral
        case tinted(Color)
        case onArtwork
    }

    @Environment(\.self) private var environment
    private let requestedEmphasis: Emphasis
    let isPlaying: Bool
    let play: () -> Void
    let shuffle: () -> Void

    public init(emphasis: Emphasis = .accent, isPlaying: Bool = false, play: @escaping () -> Void, shuffle: @escaping () -> Void) {
        requestedEmphasis = emphasis
        self.isPlaying = isPlaying
        self.play = play
        self.shuffle = shuffle
    }

    private var emphasis: Emphasis {
        switch (environment.playButtonTint, requestedEmphasis) {
        case (.blue, .accent), (.blue, .neutral), (.blue, .tinted): .tinted(Palette.control)
        case (.neutral, .tinted): .tinted(.primary)
        default: requestedEmphasis
        }
    }

    public var body: some View {
        let buttons = HStack(spacing: Spacing.m) {
            playButton
                #if os(macOS)
                .help(isPlaying ? String(localized: "Pause", bundle: .module) : String(localized: "Play", bundle: .module))
                #endif
            shuffleButton
                #if os(macOS)
                .help(String(localized: "Shuffle", bundle: .module))
                #endif
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .controlSize(.large)
        .fontWeight(.semibold)
        switch emphasis {
        case .accent:
            buttons
        case .neutral:
            buttons.tint(Color.primary)
        case .tinted, .onArtwork:
            buttons
        }
    }

    @ViewBuilder
    private var shuffleButton: some View {
        let label = Label(String(localized: "Shuffle", bundle: .module), systemImage: "shuffle")
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity)
        switch emphasis {
        case .tinted:
            Button(action: shuffle) { label.foregroundStyle(ink(.primary)) }
                .headerGlass()
                .tint(nil)
        case .accent, .neutral:
            Button(action: shuffle) { label }
                .headerGlass()
        case .onArtwork:
            Button(action: shuffle) { label }
                .buttonStyle(ArtworkButtonStyle(fill: .white.opacity(Self.artworkFill), foreground: .white))
        }
    }

    @ViewBuilder
    private var playButton: some View {
        let label = PlayPauseLabel(isPlaying: isPlaying)
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity)
        switch emphasis {
        case .accent:
            Button(action: play) { label.foregroundStyle(ink(Palette.onAccent)) }
                .headerGlass(tint: Palette.accent, hover: Palette.onAccent)
        case .tinted(let color):
            Button(action: play) { label.foregroundStyle(ink(labelColor(on: color))) }
                .headerGlass(tint: color, hover: labelColor(on: color))
        case .neutral:
            Button(action: play) { label }
                .headerGlass()
        case .onArtwork:
            Button(action: play) { label }
                .buttonStyle(ArtworkButtonStyle(fill: .white, foreground: .black))
        }
    }

    private static let artworkFill = 0.22

    private func ink(_ color: Color) -> AnyShapeStyle {
        guard environment.isEnabled else { return AnyShapeStyle(.tertiary) }
        #if os(macOS)
        guard environment.appearsActive else { return AnyShapeStyle(.primary) }
        #endif
        return AnyShapeStyle(color)
    }

    private func labelColor(on tint: Color) -> Color {
        let resolved = tint.resolve(in: environment)
        let luminance = 0.2126 * resolved.linearRed + 0.7152 * resolved.linearGreen + 0.0722 * resolved.linearBlue
        let contrastWithWhite = 1.05 / (luminance + 0.05)
        return contrastWithWhite < Self.minimumWhiteContrast ? .black : .white
    }

    private static let minimumWhiteContrast: Float = 3
}

private struct ArtworkButtonStyle: ButtonStyle {
    let fill: Color
    let foreground: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.l)
            .frame(minHeight: Self.height)
            .background(fill, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? Self.pressedOpacity : 1)
    }

    private static let height: CGFloat = 50
    private static let pressedOpacity = 0.7
}

private extension View {
    @ViewBuilder
    func headerGlass(tint: Color? = nil, hover: Color = .primary) -> some View {
        #if os(macOS)
        buttonStyle(GlassCapsuleButtonStyle(tint: tint, hover: hover))
        #else
        if let tint {
            buttonStyle(.glassProminent).tint(tint)
        } else {
            buttonStyle(.glass)
        }
        #endif
    }
}
