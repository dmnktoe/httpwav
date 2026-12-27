#if os(macOS)
import SwiftUI

struct CoverGrain: View {
    let washes: [Color]
    let drift: Double

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let near = washes.first ?? Self.monochrome
        GeometryReader { proxy in
            Rectangle()
                .colorEffect(ShaderLibrary.bundle(.module).coverGrain(
                    .float2(proxy.size), .float(displayScale), .float(drift), .float(colorScheme == .light ? 1 : 0),
                    .color(near), .color(washes.dropFirst().first ?? near)
                ))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private static let monochrome = Color(white: 0.6)

    nonisolated static func drift(for coverIDs: [String]) -> Double {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in coverIDs.joined(separator: "\n").utf8 {
            hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
        hash ^= hash >> 32
        return Double(hash % 1000) / 1000 * 2 * .pi
    }
}
#endif
