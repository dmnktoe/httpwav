#if os(macOS)
import AppKit
import SwiftUI

struct LibraryScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    @State private var scrollerStyle = NSScroller.preferredScrollerStyle

    var body: some View {
        GeometryReader { viewport in
            scrollView(contentWidth: max(0, viewport.size.width - gutter))
        }
        .onReceive(NotificationCenter.default.publisher(for: NSScroller.preferredScrollerStyleDidChangeNotification)) { _ in
            scrollerStyle = NSScroller.preferredScrollerStyle
        }
    }

    private var gutter: CGFloat {
        scrollerStyle == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
    }

    private func scrollView(contentWidth: CGFloat) -> some View {
        ScrollView {
            content()
                .frame(width: contentWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
#endif
