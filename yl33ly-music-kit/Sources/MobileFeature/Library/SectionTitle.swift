#if os(iOS)
import SwiftUI
import Tokens

struct SectionTitle: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Text(title)
                .accessibilityAddTraits(.isHeader)
            Image(systemName: "chevron.forward")
                .imageScale(.small)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .sectionHeading()
    }
}

extension View {
    func sectionHeading() -> some View {
        font(.title2.weight(.semibold))
            .tracking(-0.4)
    }
}
#endif
