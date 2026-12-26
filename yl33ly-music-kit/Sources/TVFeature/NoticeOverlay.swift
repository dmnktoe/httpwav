#if os(tvOS)
import DesignSystem
import yl33lyMusicCore
import SwiftUI
import Tokens

private struct NoticeOverlay: ViewModifier {
    let center: NoticeCenter

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let entry = center.current {
                    label(for: entry.notice)
                        .id(entry.id)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(Motion.notice, value: center.current)
    }

    private func label(for notice: Notice) -> some View {
        NoticeLabel(
            systemImage: notice.systemImage, title: notice.title, message: notice.message,
            tint: notice.key == .favorite ? Palette.favorite : tint(for: notice.severity)
        )
        .padding(Spacing.xl)
        .frame(maxWidth: TVMetric.notice)
        .glassEffect(.regular, in: .capsule)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func tint(for severity: Notice.Severity) -> Color {
        switch severity {
        case .info: Palette.accent
        case .success: Palette.success
        case .warning: Palette.warning
        case .error: Palette.error
        }
    }
}

extension View {
    func noticeOverlay(_ center: NoticeCenter) -> some View {
        modifier(NoticeOverlay(center: center))
    }
}
#endif
