import Testing
@testable import yl33lyMusicCore

@Suite("Songs downloaded for offline lists")
struct OfflineListSongsTests {
    @Test("A song that leaves every list is let go once")
    func leaving() {
        var songs = OfflineListSongs()
        #expect(songs.update(wanted: ["a", "b"], downloaded: []).isEmpty)
        #expect(songs.update(wanted: ["b"], downloaded: ["a", "b"]) == ["a"])
        #expect(songs.update(wanted: ["b"], downloaded: ["b"]).isEmpty)
    }

    @Test("A song downloaded before a list wanted it stays")
    func ownDownload() {
        var songs = OfflineListSongs()
        #expect(songs.update(wanted: ["a", "b"], downloaded: ["a"]).isEmpty)
        #expect(songs.update(wanted: [], downloaded: ["a", "b"]) == ["b"])
    }

    @Test("A song keeps belonging to the lists after its download")
    func downloaded() {
        var songs = OfflineListSongs()
        _ = songs.update(wanted: ["a"], downloaded: [])
        #expect(songs.update(wanted: ["a"], downloaded: ["a"]).isEmpty)
        #expect(songs.ids == ["a"])
    }

    @Test("A forgotten song is not let go again")
    func forgotten() {
        var songs = OfflineListSongs(ids: ["a", "b"])
        songs.forget(["a"])
        #expect(songs.update(wanted: [], downloaded: ["a", "b"]) == ["b"])
    }
}
