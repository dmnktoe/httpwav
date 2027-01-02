import SwiftUI

public struct WaveStage: View {
    let formation: WaveFormation
    let pointer: CGPoint?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var motion = WaveMotion(.colon)
    @State private var touch: WaveTouch?
    @State private var size = CGSize.zero

    public init(formation: WaveFormation, pointer: CGPoint? = nil) {
        self.formation = formation
        self.pointer = pointer
    }

    public var body: some View {
        Group {
            if reduceMotion {
                still
            } else {
                moving
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onChange(of: formation, initial: true) { move() }
        .onChange(of: pointer) { follow() }
        .accessibilityHidden(true)
    }

    private var still: some View {
        Canvas { context, size in
            WavePainter(
                pieces: formation.pieces(at: 0), time: 0, covers: DemoCovers.images, share: { $0 == formation ? 1 : 0 }
            )
            .draw(in: &context, size: size)
        }
        .id(formation)
        .transition(.opacity)
    }

    private var moving: some View {
        TimelineView(.animation(paused: isLuminanceReduced)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                WavePainter(
                    pieces: motion.pieces(at: time, touch: touch), time: time, covers: DemoCovers.images,
                    share: { motion.share(of: $0, at: time) }
                )
                .draw(in: &context, size: size)
            }
        }
        #if !os(watchOS)
        .sensoryFeedback(.selection, trigger: touchedBar)
        #endif
    }

    private var touchedBar: Int? {
        guard pointer != nil, let touch else { return nil }
        return Int(touch.point.x / Self.hapticPitch)
    }

    private func move() {
        let isFirst = motion.formation == .colon
        motion.move(to: formation, at: Date.now.timeIntervalSinceReferenceDate, after: isFirst ? Self.colonPause : 0)
    }

    private func follow() {
        let now = Date.now.timeIntervalSinceReferenceDate
        guard let pointer else {
            touch?.ended = now
            return
        }
        let point = WavePainter.canvasPoint(pointer, in: size)
        if touch == nil || touch?.ended != nil {
            touch = WaveTouch(point: point, began: now)
        } else {
            touch?.point = point
        }
    }

    private static let colonPause: TimeInterval = 0.7
    private static let hapticPitch: CGFloat = 21
}
