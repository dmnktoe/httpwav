import SwiftUI

public struct SummaryText: View {
    private let text: String?
    private let lines: Int

    @Environment(\.multilineTextAlignment) private var alignment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ text: String?, lines: Int) {
        self.text = text
        self.lines = lines
    }

    public var body: some View {
        ZStack(alignment: alignment == .center ? .top : .topLeading) {
            Text(verbatim: " ")
                .lineLimit(lines, reservesSpace: true)
                .hidden()
                .accessibilityHidden(true)
            if let text {
                Text(verbatim: text)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(reduceMotion ? .identity : .interpolate)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            } else {
                Text(verbatim: Self.placeholder)
                    .lineLimit(lines)
                    .redacted(reason: .placeholder)
                    .skeletonShimmer()
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .foregroundStyle(.secondary)
    }

    private static let placeholder = String(repeating: "Lorem ipsum dolor sit amet ", count: 4)
}
