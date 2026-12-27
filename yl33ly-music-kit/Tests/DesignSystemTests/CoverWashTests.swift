import CoreGraphics
import DesignSystem
import SwiftUI
import Testing

@MainActor struct CoverWashTests {
    @Test func aGenreGivesTheHueOfItsPicture() throws {
        let washes = CoverAccent.washes(of: GenreStyle(genre: "Electronic"))
        #expect(washes.count == 2)
        let first = try #require(washes.first).resolve(in: EnvironmentValues())
        #expect(first.red < first.green && first.red < first.blue)
    }

    @Test func theLeadCoverGivesTheColorOfTheButton() async throws {
        let lead = try image([(0.1, 0.2, 0.9)])
        let washes = await CoverAccent.washes(lead: lead, from: [lead, try image([(1, 0, 0)]), try image([(1, 0, 0)])])
        guard case .color(let accent, _) = await CoverAccent.extract(from: lead) else {
            Issue.record("The lead cover has a color")
            return
        }
        #expect(washes.count == 2)
        #expect(washes.first?.resolve(in: EnvironmentValues()) == accent.resolve(in: EnvironmentValues()))
    }

    @Test func twoDistinctColorsGiveTwoWashes() async throws {
        let washes = await CoverAccent.washes(lead: nil, from: [try image([(1, 0, 0), (1, 0, 0), (0, 0, 1)])])
        try #require(washes.count == 2)
        let first = washes[0].resolve(in: EnvironmentValues())
        let second = washes[1].resolve(in: EnvironmentValues())
        #expect(first.red > first.blue)
        #expect(second.blue > second.red)
    }

    @Test func colorsAreGatheredAcrossCovers() async throws {
        let washes = await CoverAccent.washes(lead: nil, from: [try image([(1, 0, 0)]), try image([(0, 1, 0)])])
        #expect(washes.count == 2)
    }

    @Test func similarColorsGiveOneWash() async throws {
        let washes = await CoverAccent.washes(lead: nil, from: [try image([(1, 0, 0), (1, 0.4, 0)])])
        #expect(washes.count == 1)
    }

    @Test func grayCoversGiveNoWash() async throws {
        #expect(await CoverAccent.washes(lead: nil, from: [try image([(0.5, 0.5, 0.5)])]).isEmpty)
        #expect(await CoverAccent.washes(lead: nil, from: []).isEmpty)
    }

    private func image(_ stripes: [(CGFloat, CGFloat, CGFloat)]) throws -> CGImage {
        let side = 96
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let width = CGFloat(side) / CGFloat(stripes.count)
        for (index, stripe) in stripes.enumerated() {
            context.setFillColor(red: stripe.0, green: stripe.1, blue: stripe.2, alpha: 1)
            context.fill(CGRect(x: CGFloat(index) * width, y: 0, width: width, height: CGFloat(side)))
        }
        return try #require(context.makeImage())
    }
}
