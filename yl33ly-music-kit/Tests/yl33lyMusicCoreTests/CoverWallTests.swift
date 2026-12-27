import Foundation
import LibraryStore
import Testing
@testable import yl33lyMusicCore

@Suite("Cover wall")
struct CoverWallTests {
    private let layout = CoverWallLayout.standard

    @Test("Fills both sides from the middle outwards and leaves the front free")
    func slots() {
        let slots = layout.slots
        #expect(slots.count == layout.capacity)
        #expect(slots[0].angle == -slots[1].angle)
        #expect(slots.allSatisfy { abs($0.angle) > layout.gap && abs($0.angle) < .pi / 2 })
        #expect(slots.map(\.spread) == slots.map(\.spread).sorted())
    }

    @Test("Covers don't overlap")
    func distances() {
        let positions = layout.slots.map { layout.position(of: $0) }
        for (index, first) in positions.enumerated() {
            for second in positions[(index + 1)...] {
                let offset = first - second
                #expect((offset * offset).sum().squareRoot() > 0.4)
            }
        }
    }

    @Test("A push moves a cover toward the listener")
    func push() {
        let position = layout.position(of: layout.slots[0], push: 0.1)
        #expect(abs((position.x * position.x + position.z * position.z).squareRoot() - (layout.radius - 0.1)) < 0.0001)
    }

    @Test("Levels blend between the bands")
    func levels() {
        #expect(CoverWallLayout.level(at: 0, in: [1, 0]) == 1)
        #expect(CoverWallLayout.level(at: 0.5, in: [1, 0]) == 0.5)
        #expect(CoverWallLayout.level(at: 1, in: [1, 0]) == 0)
        #expect(CoverWallLayout.level(at: 0.5, in: []) == 0)
    }

    @Test("The crate holds albums with a cover, the newest first")
    func crate() async {
        let albums = (0..<5).map { index in
            var album = AlbumRow(id: "\(index)", name: "\(index)", artist: "", artistID: nil, coverArt: index == 4 ? nil : "c\(index)")
            album.dateAdded = Date(timeIntervalSince1970: Double(index))
            return album
        }
        #expect(await AlbumCrate.recentlyAdded.pick(3, from: albums).map(\.id) == ["3", "2", "1"])
        #expect(Set(await AlbumCrate.shuffled(0).pick(9, from: albums).map(\.id)) == ["0", "1", "2", "3"])
    }
}
