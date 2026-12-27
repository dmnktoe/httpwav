import Foundation
import LibraryStore

public nonisolated struct CoverWallLayout: Sendable, Equatable {
    public struct Slot: Sendable, Equatable {
        public let angle: Float
        public let height: Float
        public let spread: Float
    }

    public let radius: Float
    public let gap: Float
    public let spacing: Float
    public let center: Float
    public let columnsPerSide: Int

    public init(radius: Float, gap: Float, spacing: Float, center: Float, columnsPerSide: Int) {
        self.radius = radius
        self.gap = gap
        self.spacing = spacing
        self.center = center
        self.columnsPerSide = columnsPerSide
    }

    public static let standard = CoverWallLayout(radius: 2.6, gap: 0.42, spacing: 0.42, center: 1.5, columnsPerSide: 7)

    public var capacity: Int { columnsPerSide * Self.rows.count * 2 }

    public var slots: [Slot] {
        var slots: [Slot] = []
        let sides: [Float] = [-1, 1]
        for column in 0..<columnsPerSide {
            let angle = gap + (Float(column) + 0.5) * spacing / radius
            let spread = columnsPerSide > 1 ? Float(column) / Float(columnsPerSide - 1) : 0
            for row in Self.rows {
                for side in sides {
                    slots.append(Slot(angle: side * angle, height: center + row * spacing, spread: spread))
                }
            }
        }
        return slots
    }

    public func position(of slot: Slot, push: Float = 0) -> SIMD3<Float> {
        let distance = radius - push
        return SIMD3(distance * sin(slot.angle), slot.height, -distance * cos(slot.angle))
    }

    public static func level(at spread: Float, in levels: [Float]) -> Float {
        guard let last = levels.indices.last else { return 0 }
        let position = min(max(spread, 0), 1) * Float(last)
        let lower = min(Int(position), last)
        let upper = min(lower + 1, last)
        return levels[lower] + (levels[upper] - levels[lower]) * (position - Float(lower))
    }

    private static let rows: [Float] = [0, 1, -1]
}

public nonisolated enum AlbumCrate: Sendable, Hashable {
    case recentlyAdded
    case shuffled(Int)

    @concurrent
    public func pick(_ count: Int, from albums: [AlbumRow]) async -> [AlbumRow] {
        let covered = albums.filter { $0.coverArt != nil }
        switch self {
        case .recentlyAdded:
            return Array(covered.sorted {
                ($0.dateAdded ?? .distantPast, $1.id) > ($1.dateAdded ?? .distantPast, $0.id)
            }.prefix(count))
        case .shuffled:
            return Array(covered.shuffled().prefix(count))
        }
    }

    public var reshuffled: AlbumCrate {
        switch self {
        case .recentlyAdded: .shuffled(0)
        case .shuffled(let round): .shuffled(round + 1)
        }
    }
}
