import Testing
@testable import yl33lyMusicCore

@Suite("Spotlight entries")
struct SpotlightEntryTests {
    private static func entry(_ id: String, title: String = "Title", hasCover: Bool = false) -> SpotlightEntry {
        SpotlightEntry(
            link: SpotlightLink(serverID: "s", kind: .album, itemID: id), title: title, subtitle: "Artist",
            coverID: "al-\(id)", hasCover: hasCover
        )
    }

    @Test("A result leads back to its item, whatever its ID contains")
    func identifiers() {
        for id in ["1", "name:a/b", "ü //x"] {
            let link = SpotlightLink(serverID: "abc", kind: .artist, itemID: id)
            #expect(SpotlightLink(identifier: link.identifier) == link)
        }
        #expect(SpotlightLink(identifier: "abc/song/1") == nil)
        #expect(SpotlightLink(identifier: "abc") == nil)
    }

    @Test("Only new, changed and removed entries are touched")
    func changes() {
        let before = ["1", "2", "3"].map { Self.entry($0) }
        let known = Dictionary(uniqueKeysWithValues: before.map { ($0.link.identifier, $0.fingerprint) })
        #expect(SpotlightEntry.changes(from: known, to: before).updated.isEmpty)

        let after = [Self.entry("1"), Self.entry("2", title: "New"), Self.entry("4")]
        let changes = SpotlightEntry.changes(from: known, to: after)
        #expect(changes.updated.map(\.link.itemID) == ["2", "4"])
        #expect(changes.removed == ["s/album/3"])
    }

    @Test("An entry is written again once its cover has arrived")
    func cover() {
        let known = ["s/album/1": Self.entry("1").fingerprint]
        #expect(SpotlightEntry.changes(from: known, to: [Self.entry("1", hasCover: true)]).updated.count == 1)
    }
}
