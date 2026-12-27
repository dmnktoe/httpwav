#if os(visionOS)
import DesignSystem
import SwiftUI
import Tokens
import yl33lyMusicCore

private struct NoticeOrnament: ViewModifier {
    let center: NoticeCenter

    func body(content: Content) -> some View {
        content.ornament(visibility: center.current == nil ? .hidden : .visible, attachmentAnchor: .scene(.top)) {
            if let notice = center.current?.notice {
                NoticeLabel(
                    systemImage: notice.systemImage, title: notice.title, message: notice.message,
                    tint: notice.key == .favorite ? Palette.favorite : notice.severity.tint,
                    actionTitle: notice.action?.title, actionSystemImage: notice.action?.systemImage
                ) {
                    if let action = notice.action { center.perform(action) }
                }
                .padding(Spacing.l)
                .frame(width: Self.width)
                .glassBackgroundEffect()
            }
        }
    }

    private static let width: CGFloat = 420
}

extension View {
    func noticeOrnament(_ center: NoticeCenter) -> some View {
        modifier(NoticeOrnament(center: center))
    }
}

extension Notice.Severity {
    fileprivate var tint: Color {
        switch self {
        case .info: Palette.accent
        case .success: Palette.success
        case .warning: Palette.warning
        case .error: Palette.error
        }
    }
}
#endif
