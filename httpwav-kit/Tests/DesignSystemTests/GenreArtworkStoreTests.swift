import CoreGraphics
import Foundation
import Testing
@testable import DesignSystem

@Suite("Genre artwork kept as images")
@MainActor
struct GenreArtworkStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    @Test("Each look has its own file")
    func fileNames() {
        let rock = GenreArtworkKey(style: GenreStyle(genre: "Rock"), isDark: true)
        #expect(rock.fileName != GenreArtworkKey(style: GenreStyle(genre: "Rock"), isDark: false).fileName)
        #expect(rock.fileName != GenreArtworkKey(style: GenreStyle(genre: "Jazz"), isDark: true).fileName)
        #expect(!rock.fileName.contains("/"))
    }

    @Test("Artwork is drawn once and then read from its file", .timeLimit(.minutes(1)), arguments: [true, false])
    func storesImage(isDark: Bool) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let key = GenreArtworkKey(style: GenreStyle(genre: "Rock"), isDark: isDark)
        let store = GenreArtworkStore(folder: folder)
        #expect(store.cached(key) == nil)
        let drawn = try #require(await store.image(for: key))
        #expect(drawn.width == Int(GenreArtworkStore.size.width * GenreArtworkStore.scale))
        #expect(store.cached(key) === drawn)
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: key.fileName).path))

        let reopened = try #require(await GenreArtworkStore(folder: folder).image(for: key))
        #expect(reopened.width == drawn.width)
        #expect(reopened.height == drawn.height)
    }

    @Test("The symbols are part of the image")
    func drawsSymbols() throws {
        let rock = try #require(GenreArtworkStore.draw(GenreArtworkKey(style: GenreStyle(genre: "Rock"), isDark: true)))
        let colors = try pixels(of: rock)
        #expect(Set(colors).count > 200)
        #expect((colors.max() ?? 0) > 150)
    }

    private func pixels(of image: CGImage) throws -> [UInt8] {
        let side = 64
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return bytes.enumerated().filter { $0.offset % 4 != 3 }.map(\.element)
    }
}
