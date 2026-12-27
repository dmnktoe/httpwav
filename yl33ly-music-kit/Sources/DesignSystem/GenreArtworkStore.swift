import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct GenreArtworkKey: Hashable, Sendable {
    let style: GenreStyle
    let isDark: Bool

    var fileName: String {
        let hue = Int((style.hue * Self.hueSteps).rounded())
        return "\(style.symbol)-\(style.accent)-\(hue)-\(isDark ? "dark" : "light").heic"
    }

    private static let hueSteps = 100_000.0
}

@MainActor
final class GenreArtworkStore {
    static let shared = GenreArtworkStore(
        folder: URL.cachesDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "yl33ly-music")
            .appending(path: "genre-artwork-\(edition)")
    )

    private let folder: URL
    private var images: [GenreArtworkKey: CGImage] = [:]
    private var recent: [GenreArtworkKey] = []
    private var loading: [GenreArtworkKey: Task<CGImage?, Never>] = [:]
    private var lastDrawing: Task<CGImage?, Never>?

    init(folder: URL) {
        self.folder = folder
    }

    func cached(_ key: GenreArtworkKey) -> CGImage? { images[key] }

    func image(for key: GenreArtworkKey) async -> CGImage? {
        if let image = images[key] {
            keep(image, for: key)
            return image
        }
        if let task = loading[key] { return await task.value }
        let file = folder.appending(path: key.fileName)
        let task = Task { () -> CGImage? in
            if let stored = await Self.read(file) { return stored }
            guard let drawn = await drawWhenIdle(key) else { return nil }
            await Self.write(drawn, to: file)
            return drawn
        }
        loading[key] = task
        let image = await task.value
        loading[key] = nil
        if let image { keep(image, for: key) }
        return image
    }

    func prepare(_ keys: [GenreArtworkKey]) async {
        for (index, key) in keys.enumerated() {
            guard !Task.isCancelled else { return }
            if index >= Self.capacity {
                let isStored = await Self.exists(folder.appending(path: key.fileName))
                if isStored { continue }
            }
            _ = await image(for: key)
        }
    }

    static func draw(_ key: GenreArtworkKey) -> CGImage? {
        let renderer = ImageRenderer(
            content: GenreCanvas(style: key.style, isDark: key.isDark, showsSymbols: true)
                .frame(width: size.width, height: size.height)
        )
        renderer.scale = scale
        renderer.isOpaque = true
        return renderer.cgImage
    }

    private func keep(_ image: CGImage, for key: GenreArtworkKey) {
        images[key] = image
        recent.removeAll { $0 == key }
        recent.append(key)
        if recent.count > Self.capacity { images[recent.removeFirst()] = nil }
    }

    private func drawWhenIdle(_ key: GenreArtworkKey) async -> CGImage? {
        let previous = lastDrawing
        let task = Task { () -> CGImage? in
            _ = await previous?.value
            try? await Task.sleep(for: Self.pause)
            await Self.scrollingToEnd()
            return Self.draw(key)
        }
        lastDrawing = task
        return await task.value
    }

    private static func scrollingToEnd() async {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.default]) { continuation.resume() }
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
    }

    @concurrent
    private nonisolated static func exists(_ file: URL) async -> Bool {
        FileManager.default.fileExists(atPath: file.path)
    }

    @concurrent
    private nonisolated static func read(_ file: URL) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    @concurrent
    private nonisolated static func write(_ image: CGImage, to file: URL) async {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.heic.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (data as Data).write(to: file, options: .atomic)
    }

    static let size = CGSize(width: 338, height: 260)
    static let scale: CGFloat = 2
    private static let edition = 1
    private static let capacity = 40
    private static let pause = Duration.milliseconds(30)
    private nonisolated static let quality = 0.92
}
