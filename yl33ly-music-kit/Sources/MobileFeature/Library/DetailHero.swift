#if os(iOS)
import DesignSystem
import LibraryStore
import SwiftUI
import Tokens
import yl33lyMusicCore

struct DetailHero<Cover: View, Details: View, Buttons: View>: View {
    let title: String
    let coverID: String?
    let backdrop: HeaderBackdrop.Source?
    let covers: CoverArtCache
    var accent: Color?
    var coverAspect: CGFloat = 1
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
        .background(alignment: .top) {
            if let backdrop {
                DetailHeroBackdrop(source: backdrop, covers: covers, coverAspect: coverAspect)
            }
        }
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

struct DetailHeroBackdrop: View {
    let source: HeaderBackdrop.Source
    let covers: CoverArtCache
    var coverAspect: CGFloat = 1

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @AppStorage(SettingsKey.headerCoverColors, store: AppProfile.defaults) private var usesCoverColors = false

    var body: some View {
        if usesCoverColors {
            HeaderBackdrop(source, covers: covers, edge: .top)
                .frame(height: DetailHeroMetrics.backdropReach + coverHeight + DetailHeroMetrics.backdropFade)
                .offset(y: -DetailHeroMetrics.backdropReach)
        }
    }

    private var coverHeight: CGFloat { DetailHeroMetrics.coverSide(verticalSizeClass) / coverAspect }
}

enum DetailHeroMetrics {
    static let margin: CGFloat = Spacing.l + Spacing.xs
    static let buttonsMaxWidth: CGFloat = 520
    static let backdropReach: CGFloat = 260
    static let backdropFade: CGFloat = 100

    static func coverSide(_ verticalSizeClass: UserInterfaceSizeClass?) -> CGFloat {
        verticalSizeClass == .compact ? CoverMetric.portrait : CoverMetric.header
    }
}
#endif
