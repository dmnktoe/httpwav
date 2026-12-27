#if os(iOS)
import SwiftUI
import Tokens

struct DetailHeadline<Details: View>: View {
    let title: String
    var isCompact = false
    @ViewBuilder let details: Details

    var body: some View {
        VStack(alignment: isCompact ? .leading : .center, spacing: Spacing.xs) {
            Text(title)
                .sectionHeading()
                .accessibilityAddTraits(.isHeader)
            details
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(isCompact ? .leading : .center)
        .frame(maxWidth: isCompact ? .infinity : nil, alignment: .leading)
    }
}
#endif
