#if os(iOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct TrackFacetBar: View {
    @Bindable var filter: TrackFacetFilter

    var body: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer {
                HStack(spacing: Spacing.s) {
                    ForEach(filter.facets.all, id: \.self) { facet in
                        chip(facet)
                    }
                }
            }
            .padding(.vertical, Spacing.s)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .contentMargins(.horizontal, DetailHeroMetrics.margin, for: .scrollContent)
        .sensoryFeedback(.selection, trigger: filter.selection)
    }

    private func chip(_ facet: TrackFacet) -> some View {
        let isSelected = filter.selection == facet
        return Button {
            withAnimation(Motion.standard) { filter.selection = isSelected ? nil : facet }
        } label: {
            HStack(spacing: Spacing.xs) {
                if isSelected {
                    Image(systemName: "xmark")
                        .imageScale(.small)
                } else if case .mood(let mood) = facet {
                    Image(systemName: mood.systemImage)
                        .imageScale(.small)
                }
                Text(verbatim: facet.title)
            }
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(isSelected ? Color.black : Color.primary)
            .padding(.horizontal, Spacing.l)
            .frame(minHeight: Self.height)
            .contentShape(.capsule)
            .glassEffect(.regular.tint(Palette.favorite.opacity(isSelected ? 1 : Self.restingTint)).interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: facet.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static let height: CGFloat = 36
    private static let restingTint = 0.18
}
#endif
