#if os(macOS)
import SwiftUI

struct CoverGrain: View {
    let tint: Color?
    let shape: GrainShape

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .colorEffect(ShaderLibrary.bundle(.module).coverGrain(
                    .float2(proxy.size), .float(Double(shape.form)), .float(shape.shift),
                    .float(colorScheme == .light ? 1 : 0),
                    .color(tint ?? Self.monochrome)
                ))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private static let monochrome = Color(white: 0.6)
}

nonisolated struct GrainShape: Equatable {
    let form: Int
    let shift: Double

    init(for coverIDs: [String]) {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in coverIDs.joined(separator: "\n").utf8 {
            hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
        hash ^= hash >> 32
        form = Int(hash % UInt64(Self.forms))
        shift = Double((hash >> 8) % 101) / 100 * Self.reach
    }

    static let forms = 4
    static let reach = 0.6
}
#endif
