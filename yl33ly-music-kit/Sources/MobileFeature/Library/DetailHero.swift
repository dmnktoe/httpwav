#if os(iOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens

struct DetailHero<Cover: View, Details: View, Buttons: View>: View {
    let title: String
    let coverID: String?
    let covers: CoverArtCache
    var accent: Color?
    @ViewBuilder let cover: Cover
    @ViewBuilder let details: Details
    @ViewBuilder let buttons: (Color) -> Buttons

    @State private var coverAccent: CoverAccent?
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        VStack(spacing: Spacing.xl) {
            VStack(spacing: Spacing.l) {
                cover
                    .elevation(.tile)
                    .frame(maxWidth: DetailHeroMetrics.coverSide(verticalSizeClass))
                DetailHeadline(title: title) { details }
            }
            buttons(accentColor)
                .frame(maxWidth: DetailHeroMetrics.buttonsMaxWidth)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, DetailHeroMetrics.margin)
        .padding(.top, Spacing.s)
        .tint(accentColor)
        .animation(Motion.standard, value: coverAccent)
        .task(id: coverID) {
            guard let coverID, let image = try? await covers.image(id: coverID, size: .large) else { return }
            let accent = await CoverAccent.extract(from: image)
            guard !Task.isCancelled else { return }
            coverAccent = accent
        }
    }

    private var accentColor: Color {
        if let accent { return accent }
        return switch coverAccent {
        case .color(let color, _): color
        case .monochrome: Color.primary
        case nil: Palette.accent
        }
    }
}

enum DetailHeroMetrics {
    static let margin: CGFloat = Spacing.l + Spacing.xs
    static let buttonsMaxWidth: CGFloat = 520

    static func coverSide(_ verticalSizeClass: UserInterfaceSizeClass?) -> CGFloat {
        verticalSizeClass == .compact ? CoverMetric.portrait : CoverMetric.header
    }
}
#endif
