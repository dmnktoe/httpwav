#if os(iOS) || os(watchOS)
import NowPlayingShare
import SwiftUI
import Tokens
import UIKit
import WidgetKit

extension Color {
    init(_ tint: WidgetTint) {
        self.init(red: tint.red, green: tint.green, blue: tint.blue)
    }
}

extension WidgetTint {
    func backgroundGradient(adaptsInk: Bool) -> LinearGradient {
        let base = adaptsInk ? surface : legible
        return LinearGradient(
            stops: [
                .init(color: Color(base), location: 0),
                .init(color: Color(base), location: Self.gradientHold),
                .init(color: Color(base.brightened(by: Self.surfaceDrop)), location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

extension EnvironmentValues {
    @Entry var widgetSurface: Color?
}

extension WidgetTint? {
    var chromatic: WidgetTint? {
        flatMap { $0.hsb.saturation < WidgetTint.neutralSaturation ? nil : $0 }
    }
}

struct WidgetBackground: View {
    let tint: WidgetTint?
    var adaptsInk = true

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let tint = tint.chromatic {
            tint.backgroundGradient(adaptsInk: adaptsInk)
        } else {
            LinearGradient(colors: colorScheme == .dark ? Self.dark : Self.light, startPoint: .top, endPoint: .bottom)
        }
    }

    private static let light = [Color.white, Color(red: 0.949, green: 0.949, blue: 0.957)]
    private static let dark = [Color(red: 0.11, green: 0.11, blue: 0.118), Color.black]
}

struct WidgetInk: ViewModifier {
    let tint: WidgetTint?

    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.primary)
            .environment(\.widgetSurface, surface)
            .environment(\.colorScheme, scheme)
    }

    private var scheme: ColorScheme {
        guard showsBackground else { return .dark }
        guard let tint = tint.chromatic else { return colorScheme }
        return tint.prefersDarkInk ? .light : .dark
    }

    private var surface: Color? {
        guard showsBackground else { return .black }
        return tint.chromatic.map { Color($0.surface) }
    }
}

struct WidgetControlFill: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.colorScheme == .dark ? .white.opacity(Self.onDark) : .black.opacity(Self.onLight)
    }

    private static let onDark = 0.2
    private static let onLight = 0.07
}

struct LogoMark: View {
    let height: CGFloat

    var body: some View {
        ZStack {
            LogoGlyph.back
                .subtracting(LogoGlyph.front)
                .opacity(Self.backOpacity)
            LogoGlyph.front
        }
        .frame(width: height * LogoGlyph.aspect, height: height)
        .accessibilityHidden(true)
    }

    private static let backOpacity = 0.55
}

struct LogoGlyph: Shape {
    struct Outline {
        let start: CGPoint
        let curves: [[CGFloat]]
    }

    let outlines: [Outline]
    var dots: [CGRect] = []

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for outline in outlines {
            path.move(to: outline.start)
            for curve in outline.curves {
                path.addCurve(
                    to: CGPoint(x: curve[4], y: curve[5]),
                    control1: CGPoint(x: curve[0], y: curve[1]), control2: CGPoint(x: curve[2], y: curve[3])
                )
            }
            path.closeSubpath()
        }
        for dot in dots {
            path.addEllipse(in: dot)
        }
        let fit = min(rect.width / Self.extent.width, rect.height / Self.extent.height)
        return path.applying(
            CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: fit, y: fit)
                .translatedBy(x: -Self.extent.midX, y: -Self.extent.midY)
        )
    }

    static let aspect = extent.width / extent.height

    private static let extent = CGRect(x: 37, y: 225, width: 926, height: 550)

    static let front = LogoGlyph(
        outlines: [
            Outline(start: CGPoint(x: 711, y: 764), curves: [
                [689, 763, 664, 754, 646, 741],
                [628, 729, 615, 708, 604, 688],
                [593, 668, 588, 643, 580, 621],
                [571, 598, 565, 575, 555, 554],
                [545, 532, 532, 514, 522, 493],
                [511, 472, 498, 451, 491, 428],
                [485, 406, 477, 380, 481, 358],
                [484, 337, 496, 314, 512, 300],
                [528, 287, 556, 277, 577, 278],
                [598, 279, 624, 292, 639, 307],
                [654, 322, 661, 346, 667, 368],
                [672, 391, 667, 419, 673, 440],
                [678, 461, 689, 492, 701, 494],
                [713, 496, 736, 472, 745, 454],
                [753, 436, 749, 409, 751, 386],
                [753, 363, 751, 337, 758, 315],
                [765, 293, 776, 268, 791, 254],
                [807, 239, 831, 228, 852, 226],
                [873, 225, 901, 231, 919, 243],
                [938, 255, 954, 278, 961, 298],
                [968, 319, 966, 343, 961, 366],
                [957, 388, 946, 411, 936, 433],
                [926, 454, 913, 475, 901, 496],
                [890, 516, 879, 535, 870, 557],
                [860, 578, 853, 602, 845, 624],
                [836, 646, 830, 671, 819, 691],
                [807, 711, 794, 731, 776, 743],
                [758, 755, 732, 764, 711, 764]
            ])
        ],
        dots: [
            CGRect(x: 38, y: 378, width: 124, height: 124),
            CGRect(x: 38, y: 526, width: 124, height: 124)
        ]
    )

    static let back = LogoGlyph(
        outlines: [
            Outline(start: CGPoint(x: 429, y: 774), curves: [
                [409, 774, 386, 767, 369, 755],
                [351, 743, 336, 722, 325, 704],
                [313, 685, 309, 663, 301, 642],
                [294, 622, 289, 601, 280, 580],
                [271, 559, 259, 539, 249, 519],
                [238, 499, 226, 481, 218, 461],
                [210, 440, 200, 419, 199, 398],
                [198, 376, 201, 350, 211, 333],
                [221, 315, 242, 299, 260, 293],
                [279, 287, 305, 287, 324, 294],
                [342, 302, 362, 321, 372, 339],
                [383, 357, 384, 381, 388, 402],
                [391, 424, 386, 449, 392, 468],
                [399, 486, 413, 511, 426, 512],
                [439, 514, 461, 493, 470, 476],
                [478, 459, 473, 432, 477, 411],
                [480, 389, 479, 365, 488, 346],
                [498, 327, 514, 306, 532, 297],
                [550, 288, 576, 286, 595, 292],
                [613, 297, 634, 313, 644, 331],
                [654, 348, 656, 375, 654, 396],
                [653, 417, 643, 438, 635, 459],
                [627, 479, 615, 497, 605, 517],
                [595, 538, 584, 559, 576, 580],
                [568, 601, 564, 622, 557, 643],
                [550, 664, 546, 686, 534, 704],
                [523, 723, 508, 744, 490, 755],
                [473, 767, 450, 774, 429, 774]
            ])
        ]
    )
}

struct WidgetCover: View {
    let key: String?
    let cornerRadius: CGFloat

    var body: some View {
        ZStack {
            if let key, let data = NowPlayingShare.readCover(key), let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .widgetAccentedRenderingMode(Self.accentedMode)
                    .aspectRatio(1, contentMode: .fill)
            } else {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(.quaternary)
                        .overlay {
                            Image(systemName: "music.note")
                                .font(.system(size: proxy.size.width * Self.glyphShare, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(Self.shadowOpacity), radius: Self.shadowRadius, y: Self.shadowOffset)
        .accessibilityHidden(true)
    }

    #if os(watchOS)
    private static var accentedMode: WidgetAccentedRenderingMode { .accentedDesaturated }
    #else
    private static var accentedMode: WidgetAccentedRenderingMode { .fullColor }
    #endif

    private static let glyphShare: CGFloat = 0.4
    private static let shadowOpacity = 0.18
    private static let shadowRadius: CGFloat = 6
    private static let shadowOffset: CGFloat = 3
}

struct LiveTag: View {
    var body: some View {
        HStack(spacing: Spacing.xs) {
            Circle()
                .fill(.red)
                .frame(width: Self.dot, height: Self.dot)
            Text("Live", bundle: .module)
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
                .kerning(Self.kerning)
        }
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, Spacing.xxs)
        .background(WidgetControlFill(), in: .capsule)
        .widgetAccentable()
    }

    private static let dot: CGFloat = 6
    private static let kerning: CGFloat = 0.4
}

struct WidgetCapsuleLabel: View {
    let title: String
    let systemImage: String

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.widgetSurface) private var surface
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .foregroundStyle(isSolid ? label : Color.primary)
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.xs + Spacing.xxs)
            .background(isSolid ? AnyShapeStyle(Color.primary) : AnyShapeStyle(WidgetControlFill()), in: .capsule)
    }

    private var isSolid: Bool { renderingMode == .fullColor }
    private var label: Color { surface ?? (colorScheme == .dark ? .black : .white) }
}

struct WidgetRoundLabel: View {
    let title: String
    let systemImage: String
    let diameter: CGFloat

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: diameter * Self.glyphShare, weight: .semibold))
            .frame(width: diameter, height: diameter)
            .background(WidgetControlFill(), in: .circle)
            .accessibilityLabel(Text(title))
    }

    private static let glyphShare: CGFloat = 0.4
}

enum WidgetText {
    static let secondary = Color.primary.opacity(0.72)
    static let tertiary = Color.primary.opacity(0.55)
    static let separator = Color.primary.opacity(0.16)

    static var playTitle: String { String(localized: "Play", bundle: .module) }
    static var pauseTitle: String { String(localized: "Pause", bundle: .module) }
    static var nextTitle: String { String(localized: "Next", bundle: .module) }
    static var nextStationTitle: String { String(localized: "Next Station", bundle: .module) }
}

struct WidgetSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(WidgetText.secondary)
            .lineLimit(1)
            .widgetAccentable()
    }
}
#endif
