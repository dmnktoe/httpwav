#if os(tvOS)
import SwiftUI
import Tokens

struct Shelf<Cards: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let cards: Cards

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: TVMetric.cardGap) {
                    cards.frame(width: TVMetric.card)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .focusSection()
    }
}

struct CardGrid<Cards: View>: View {
    @ViewBuilder let cards: Cards

    var body: some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: TVMetric.sectionGap) {
            cards
        }
    }

    private static var columns: [GridItem] {
        [GridItem(.adaptive(minimum: TVMetric.card), spacing: TVMetric.cardGap, alignment: .top)]
    }
}
#endif
