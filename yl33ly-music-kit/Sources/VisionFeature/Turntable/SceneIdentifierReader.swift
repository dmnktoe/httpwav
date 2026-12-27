#if os(visionOS)
import SwiftUI
import UIKit

struct SceneIdentifierReader: UIViewRepresentable {
    let report: (String) -> Void

    func makeUIView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.report = report
        return view
    }

    func updateUIView(_ view: ReaderView, context: Context) {}

    final class ReaderView: UIView {
        var report: ((String) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let identifier = window?.windowScene?.session.persistentIdentifier else { return }
            Task { report?(identifier) }
        }
    }
}
#endif
