import LibraryStore
import Testing
@testable import yl33lyMusicCore

@Suite("What a playlist summary is based on")
struct PlaylistFactsTests {
    private func track(_ id: String, artist: String, genre: String = "Ambient", year: Int = 0) -> TrackRow {
        TrackRow(
            id: id, title: id, artist: artist, album: "Album", albumID: "album", albumArtist: artist, albumArtistID: artist,
            genre: genre, year: year
        )
    }

    private var rows: [TrackRow] {
        [
            track("1", artist: "B", year: 2004), track("2", artist: "A", year: 1998), track("3", artist: "B"),
            track("4", artist: "C", genre: "Rock", year: 2011), track("5", artist: "A"),
        ]
    }

    @Test("Artists and genres rank by songs, ties by name")
    func ranking() throws {
        let facts = try #require(PlaylistFacts(name: "Evening", rows: rows))
        #expect(facts.artists == ["A", "B", "C"])
        #expect(facts.genres == ["Ambient", "Rock"])
        #expect(facts.moods == [.chill])
        #expect(facts.years == 1998...2011)
    }

    @Test("The order of the songs doesn't change the request")
    func order() {
        let facts = PlaylistFacts(name: "Evening", rows: rows)
        #expect(facts == PlaylistFacts(name: "Evening", rows: rows.reversed()))
    }

    @Test("Short playlists get no summary")
    func tooShort() {
        #expect(PlaylistFacts(name: "Short", rows: Array(rows.prefix(4))) == nil)
    }

    @Test("Answers lose quotation marks and line breaks, long ones are dropped")
    func cleaning() {
        #expect(PlaylistSummaries.cleaned("“Calm music\nfor the evening.”") == "Calm music for the evening.")
        #expect(PlaylistSummaries.cleaned(" \n") == nil)
        #expect(PlaylistSummaries.cleaned(String(repeating: "a", count: 300)) == nil)
    }
}
