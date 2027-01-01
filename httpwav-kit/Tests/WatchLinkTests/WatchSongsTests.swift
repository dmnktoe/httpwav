import Foundation
import Testing
import WatchLink

@Suite("Songs kept on the watch")
struct WatchSongsTests {
    private static func list(_ id: String, _ trackIDs: [String]) -> WatchTrackList {
        WatchTrackList(
            collection: .playlist(id), title: id, subtitle: "",
            tracks: trackIDs.map { WatchTrack(id: $0, title: $0, artist: "") }, total: trackIDs.count
        )
    }

    private static func folder() -> WatchSongFolder {
        WatchSongFolder(root: .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory))
    }

    private static func song(_ bytes: Int) throws -> URL {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try Data(count: bytes).write(to: file)
        return file
    }

    @Test("A song in two lists is requested once and in order")
    func missingSongs() {
        var shelf = WatchShelf(lists: [Self.list("a", ["1", "2", "1"]), Self.list("b", ["2", "3"])])
        #expect(shelf.missing == ["1", "2", "3"])
        shelf.store("2", bytes: 10)
        #expect(shelf.missing == ["1", "3"])
    }

    @Test("Only a smart list that is cut off is a part that the iPhone and the server choose differently")
    func partOfSmartList() {
        var list = Self.list("a", ["1", "2"])
        list.total = 300
        #expect(!list.isPartOfSmartList)
        list.collection = .smartList(.favorites)
        #expect(list.isPartOfSmartList)
        list.total = 2
        #expect(!list.isPartOfSmartList)
    }

    @Test("Progress counts each song once")
    func progress() {
        var shelf = WatchShelf(lists: [Self.list("a", ["1", "2", "1"])])
        shelf.store("1", bytes: 30)
        #expect(shelf.progress(of: .playlist("a")) == WatchShelf.Progress(stored: 1, total: 2, bytes: 30))
        shelf.store("2", bytes: 12)
        #expect(shelf.progress(of: .playlist("a"))?.isComplete == true)
        #expect(shelf.progress(of: .playlist("b")) == nil)
    }

    @Test("The tapped song starts, in the order of the list on screen instead of the older kept one")
    func startsTappedSong() throws {
        var generator = SystemRandomNumberGenerator()
        let shelf = WatchShelf(lists: [Self.list("a", ["1", "2", "3"])], sizes: ["1": 5, "2": 5, "3": 5])
        let shown = Self.list("a", ["3", "new", "1", "2"])
        let order = try #require(shelf.order(of: shown, startAt: 2, using: &generator))
        #expect(order.current.track.id == "1")
        #expect(order.entries.map(\.track.id) == ["3", "1", "2"])
    }

    @Test("A list without any stored song gives no order")
    func nothingStored() {
        var generator = SystemRandomNumberGenerator()
        #expect(WatchShelf().order(of: Self.list("a", ["1"]), startAt: 0, using: &generator) == nil)
    }

    @Test("Removing a list drops only the songs no other list uses")
    func removesUnused() {
        var shelf = WatchShelf(
            lists: [Self.list("a", ["1", "2"]), Self.list("b", ["2"])], sizes: ["1": 5, "2": 6]
        )
        shelf.remove(.playlist("a"))
        #expect(shelf.dropUnused() == ["1"])
        #expect(shelf.sizes == ["2": 6])
    }

    @Test("Keeping a list again replaces it")
    func replacesList() {
        var shelf = WatchShelf()
        shelf.keep(Self.list("a", ["1"]))
        shelf.keep(Self.list("a", ["1", "2"]))
        #expect(shelf.lists == [Self.list("a", ["1", "2"])])
    }

    @Test("Lists and songs are read back from disk")
    func survivesRestart() throws {
        let folder = Self.folder()
        let delivery = WatchSongDelivery(serverID: "https://music/user", trackID: "tr/1 ä")
        #expect(try folder.adopt(Self.song(64), for: delivery) == 64)
        try folder.save([Self.list("a", [delivery.trackID])], serverID: delivery.serverID)
        let shelf = folder.shelf(serverID: delivery.serverID)
        #expect(shelf.lists == [Self.list("a", [delivery.trackID])])
        #expect(shelf.sizes == [delivery.trackID: 64])
        folder.remove([delivery.trackID], serverID: delivery.serverID)
        #expect(folder.shelf(serverID: delivery.serverID).sizes.isEmpty)
    }

    @Test("Songs of a removed account go away, the others stay")
    func removesServers() throws {
        let folder = Self.folder()
        for serverID in ["one", "two"] {
            _ = try folder.adopt(Self.song(8), for: WatchSongDelivery(serverID: serverID, trackID: "1"))
        }
        folder.removeServers(except: ["two"])
        #expect(folder.shelf(serverID: "one").sizes.isEmpty)
        #expect(folder.shelf(serverID: "two").sizes == ["1": 8])
    }

    @Test("A delivery survives the trip through the file metadata")
    func deliveryMetadata() {
        let delivery = WatchSongDelivery(serverID: "s", trackID: "t")
        #expect(WatchSongDelivery(metadata: delivery.metadata) == delivery)
        #expect(WatchSongDelivery(metadata: nil) == nil)
    }

    @Test("Trimming drops the oldest songs, except the ones in use")
    func trimming() throws {
        let folder = Self.folder()
        for (age, trackID) in ["new", "middle", "old", "used"].enumerated() {
            _ = try folder.adopt(Self.song(1), for: WatchSongDelivery(serverID: "s", trackID: trackID))
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSinceNow: TimeInterval(-60 * age))],
                ofItemAtPath: folder.file(trackID: trackID, serverID: "s").path
            )
        }
        folder.trim(serverID: "s", to: 2, keeping: ["used"])
        #expect(Set(folder.shelf(serverID: "s").sizes.keys) == ["new", "middle", "used"])
    }
}
