import SwiftUI
import Tokens

public struct DownloadRing: View {
    let progress: Double
    let side: CGFloat

    public init(progress: Double, side: CGFloat) {
        self.progress = progress
        self.side = side
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        let lineWidth = side * Self.lineShare
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, Self.minimumProgress), 1))
                .stroke(.tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : Motion.standard, value: progress)
            Image(systemName: "arrow.down")
                .font(.system(size: side * Self.glyphShare, weight: .bold))
                .foregroundStyle(.secondary)
        }
        .padding(lineWidth / 2)
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private static let lineShare: CGFloat = 0.12
    private static let glyphShare: CGFloat = 0.42
    private static let minimumProgress = 0.03
}
