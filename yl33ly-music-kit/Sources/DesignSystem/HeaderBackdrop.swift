import LibraryStore
import SwiftUI
import Tokens

public struct HeaderBackdrop: View {
    public enum Source: Equatable, Sendable {
        case covers([String])
        case genre(String)
    }

    let source: Source
    let covers: CoverArtCache
    let edge: Edge

    @State private var loaded: HeaderWashes?

    public init(_ source: Source, covers: CoverArtCache, edge: Edge) {
        self.source = source
        self.covers = covers
        self.edge = edge
    }

    private var washes: HeaderWashes? {
        switch source {
        case .genre(let genre):
            HeaderWashes(ids: [genre], colors: CoverAccent.washes(of: GenreStyle(genre: genre)))
        case .covers(let ids):
            HeaderWashes.cached(ids, covers: covers) ?? (loaded?.ids.first == ids.first ? loaded : nil)
        }
    }

    public var body: some View {
        let washes = washes
        ZStack {
            Color.clear
            if let washes, !washes.ids.isEmpty {
                CoverGrain(washes: washes.colors, drift: CoverGrain.drift(for: washes.ids), edge: edge)
                    .id(washes.ids)
                    .transition(.opacity)
            }
        }
        .animation(Motion.standard, value: washes)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .task(id: source) {
            guard case .covers(let ids) = source else { return }
            let washes = await HeaderWashes.load(ids, covers: covers)
            guard !Task.isCancelled else { return }
            loaded = washes
        }
    }
}

struct HeaderWashes: Equatable {
    let ids: [String]
    let colors: [Color]

    private struct Key: Hashable {
        let cache: ObjectIdentifier
        let ids: [String]
    }

    @MainActor private static var known: [Key: [Color]] = [:]
    private static let limit = 256

    @MainActor
    static func cached(_ ids: [String], covers: CoverArtCache) -> HeaderWashes? {
        known[Key(cache: ObjectIdentifier(covers), ids: ids)].map { HeaderWashes(ids: ids, colors: $0) }
    }

    @MainActor
    static func load(_ ids: [String], covers: CoverArtCache) async -> HeaderWashes {
        if let cached = cached(ids, covers: covers) { return cached }
        let size: CoverSize = ids.count == 4 ? .grid : .large
        let unique = Set(ids)
        async let leadImage = image(of: ids.first, size: .large, covers: covers)
        let images = await withTaskGroup(of: CGImage?.self) { group in
            for id in unique {
                group.addTask { await image(of: id, size: size, covers: covers) }
            }
            var images: [CGImage] = []
            for await image in group {
                if let image { images.append(image) }
            }
            return images
        }
        let lead = await leadImage
        let colors = await CoverAccent.washes(lead: lead, from: images)
        if images.count == unique.count, lead != nil || ids.isEmpty {
            if known.count >= limit, let oldest = known.keys.first { known.removeValue(forKey: oldest) }
            known[Key(cache: ObjectIdentifier(covers), ids: ids)] = colors
        }
        return HeaderWashes(ids: ids, colors: colors)
    }

    @MainActor
    private static func image(of id: String?, size: CoverSize, covers: CoverArtCache) async -> CGImage? {
        guard let id else { return nil }
        if let cached = covers.cachedImage(id: id, size: size) { return cached }
        return try? await covers.image(id: id, size: size)
    }
}
