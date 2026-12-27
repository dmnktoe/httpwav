import CoreGraphics
import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

public nonisolated enum CoverAccent: Equatable, Sendable {
    case color(Color, wash: Color)
    case monochrome

    public static let muddyHues: ClosedRange<CGFloat> = 0.11...0.21

    @concurrent
    public static func extract(from image: CGImage) async -> CoverAccent? {
        guard let pixels = sample(image) else { return nil }
        guard let dominant = dominantBucket(of: pixels) else { return .monochrome }
        let (hue, saturation, _) = dominant.hsb
        return .color(
            dominant.accent,
            wash: Color(
                hue: hue, saturation: min(max(saturation * washSaturationBoost, washMinimumSaturation), 1),
                brightness: washBrightness
            )
        )
    }

    @concurrent
    public static func washes(lead: CGImage?, from images: [CGImage]) async -> [Color] {
        var buckets = Array(repeating: Bucket(), count: hueBuckets)
        var chromaticPixels = 0
        var pixelCount = 0
        for pixels in images.compactMap(sample) {
            chromaticPixels += collect(pixels, into: &buckets)
            pixelCount += pixels.count / 4
        }
        let isChromatic = pixelCount > 0 && CGFloat(chromaticPixels) >= CGFloat(pixelCount) * minimumChromaticShare
        let ranked = isChromatic ? buckets.filter { $0.weight > 0 }.sorted { $0.weight > $1.weight } : []
        guard let first = lead.flatMap(sample).flatMap(dominantBucket) ?? ranked.first else { return [] }
        let second = ranked.first { bucket in
            let distance = abs(bucket.hsb.hue - first.hsb.hue)
            return min(distance, 1 - distance) >= minimumHueDistance
                && bucket.weight >= ranked[0].weight * minimumSecondShare
        }
        return [first, second].compactMap { $0?.wash }
    }

    public static func washes(of style: GenreStyle) -> [Color] {
        [style.hue, GenreStyle.wrapped(style.hue + style.lift * 0.6)].map { hue in
            let hue = CGFloat(hue)
            guard !muddyHues.contains(hue) else { return unadjusted(hue: hue, saturation: saturationRange.upperBound) }
            return readable(Shade(hue: hue, saturation: saturationRange.upperBound, brightness: brightnessRange.upperBound))
        }
    }

    private static func unadjusted(hue: CGFloat, saturation: CGFloat) -> Color {
        Color(
            hue: hue, saturation: min(max(saturation, saturationRange.lowerBound), saturationRange.upperBound),
            brightness: brightnessRange.upperBound
        )
    }

    private static func dominantBucket(of pixels: [UInt8]) -> Bucket? {
        var buckets = Array(repeating: Bucket(), count: hueBuckets)
        let chromaticPixels = collect(pixels, into: &buckets)
        guard CGFloat(chromaticPixels) >= CGFloat(pixels.count / 4) * minimumChromaticShare,
              let dominant = buckets.max(by: { $0.weight < $1.weight }), dominant.weight > 0 else { return nil }
        return dominant
    }

    private static func collect(_ pixels: [UInt8], into buckets: inout [Bucket]) -> Int {
        var chromaticPixels = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let red = CGFloat(pixels[index]) / 255
            let green = CGFloat(pixels[index + 1]) / 255
            let blue = CGFloat(pixels[index + 2]) / 255
            let (hue, saturation, brightness) = hsb(red, green, blue)
            guard saturation >= minimumSaturation, brightness >= minimumBrightness else { continue }
            chromaticPixels += 1
            let bucket = min(Int(hue * CGFloat(hueBuckets)), hueBuckets - 1)
            buckets[bucket].add(red: red, green: green, blue: blue, weight: saturation * brightness)
        }
        return chromaticPixels
    }

    private struct Shade {
        var hue: CGFloat
        var saturation: CGFloat
        var brightness: CGFloat

        var luminance: CGFloat {
            let (red, green, blue) = rgb
            func linear(_ value: CGFloat) -> CGFloat {
                value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }

        var rgb: (CGFloat, CGFloat, CGFloat) {
            let sector = (hue * 6).truncatingRemainder(dividingBy: 6)
            let chroma = brightness * saturation
            let second = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
            let base = brightness - chroma
            let (red, green, blue): (CGFloat, CGFloat, CGFloat) = switch Int(sector) {
            case 0: (chroma, second, 0)
            case 1: (second, chroma, 0)
            case 2: (0, chroma, second)
            case 3: (0, second, chroma)
            case 4: (second, 0, chroma)
            default: (chroma, 0, second)
            }
            return (red + base, green + base, blue + base)
        }

        func lifted(toLuminance target: CGFloat) -> Shade {
            var shade = self
            while shade.luminance < target {
                if shade.brightness < 1 {
                    shade.brightness = min(1, shade.brightness + adjustmentStep)
                } else if shade.saturation > minimumReadableSaturation {
                    shade.saturation = max(minimumReadableSaturation, shade.saturation - adjustmentStep)
                } else {
                    break
                }
            }
            return shade
        }

        func lowered(toLuminance target: CGFloat) -> Shade {
            var shade = self
            while shade.luminance > target, shade.brightness > minimumReadableBrightness {
                shade.brightness = max(minimumReadableBrightness, shade.brightness - adjustmentStep)
            }
            return shade
        }

        var platformColor: PlatformColor {
            let (red, green, blue) = rgb
            return PlatformColor(red: red, green: green, blue: blue, alpha: 1)
        }
    }

    private static func readable(_ shade: Shade) -> Color {
        let dark = shade.lifted(toLuminance: darkBackgroundMinimum).platformColor
        let light = shade.lowered(toLuminance: lightBackgroundMaximum).platformColor
        #if canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
        #else
        return Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light })
        #endif
    }

    private static func hsb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        let maximum = max(red, green, blue)
        let delta = maximum - min(red, green, blue)
        guard delta > 0.0001, maximum > 0 else { return (0, 0, maximum) }
        var hue: CGFloat
        switch maximum {
        case red: hue = ((green - blue) / delta).truncatingRemainder(dividingBy: 6)
        case green: hue = (blue - red) / delta + 2
        default: hue = (red - green) / delta + 4
        }
        hue /= 6
        if hue < 0 { hue += 1 }
        return (hue, delta / maximum, maximum)
    }

    private static func sample(_ image: CGImage) -> [UInt8]? {
        var pixels = [UInt8](repeating: 0, count: sampleSide * sampleSide * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                      data: buffer.baseAddress, width: sampleSide, height: sampleSide, bitsPerComponent: 8,
                      bytesPerRow: sampleSide * 4, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: sampleSide, height: sampleSide))
            return true
        }
        return drawn ? pixels : nil
    }

    private struct Bucket {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var weight: CGFloat = 0

        mutating func add(red: CGFloat, green: CGFloat, blue: CGFloat, weight: CGFloat) {
            self.red += red * weight
            self.green += green * weight
            self.blue += blue * weight
            self.weight += weight
        }

        var hsb: (hue: CGFloat, saturation: CGFloat, brightness: CGFloat) {
            CoverAccent.hsb(red / weight, green / weight, blue / weight)
        }

        var accent: Color {
            let (hue, saturation, brightness) = hsb
            return readable(Shade(
                hue: hue,
                saturation: min(max(saturation, saturationRange.lowerBound), saturationRange.upperBound),
                brightness: min(max(brightness, brightnessRange.lowerBound), brightnessRange.upperBound)
            ))
        }

        var wash: Color {
            muddyHues.contains(hsb.hue) ? unadjusted(hue: hsb.hue, saturation: hsb.saturation) : accent
        }
    }

    private static let sampleSide = 32
    private static let hueBuckets = 18
    private static let minimumHueDistance: CGFloat = 0.14
    private static let minimumSecondShare: CGFloat = 0.08
    private static let minimumSaturation: CGFloat = 0.15
    private static let minimumBrightness: CGFloat = 0.15
    private static let minimumChromaticShare: CGFloat = 0.02
    private static let saturationRange: ClosedRange<CGFloat> = 0.45...0.9
    private static let brightnessRange: ClosedRange<CGFloat> = 0.45...0.85
    private static let washSaturationBoost: CGFloat = 1.3
    private static let washMinimumSaturation: CGFloat = 0.75
    private static let washBrightness: CGFloat = 0.92
    private static let minimumContrast: CGFloat = 4.5
    private static let darkBackgroundLuminance: CGFloat = 0.013
    private static var darkBackgroundMinimum: CGFloat { minimumContrast * (darkBackgroundLuminance + 0.05) - 0.05 }
    private static var lightBackgroundMaximum: CGFloat { 1.05 / minimumContrast - 0.05 }
}

private let adjustmentStep: CGFloat = 0.02
private let minimumReadableSaturation: CGFloat = 0.2
private let minimumReadableBrightness: CGFloat = 0.2

#if canImport(AppKit)
private typealias PlatformColor = NSColor
#else
private typealias PlatformColor = UIColor
#endif
