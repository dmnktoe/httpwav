#if os(iOS)
import SwiftUI
import Tokens

struct DetailHeadline<Details: View>: View {
    let title: String
    @ViewBuilder let details: Details

    var body: some View {
        VStack(spacing: Spacing.xs) {
            Text(title)
                .sectionHeading()
                .accessibilityAddTraits(.isHeader)
            details
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }
}
#endif
