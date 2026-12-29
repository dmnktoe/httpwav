import Foundation
import LibraryStore
import Testing
@testable import yl33lyMusicCore

@Suite("What a playlist summary is based on")
struct PlaylistFactsTests {
    private func track(_ id: String, artist: String, genre: String = "Ambient", year: Int = 0, bpm: Int = 0) -> TrackRow {
        TrackRow(
            id: id, title: id, artist: artist, album: "Album", albumID: "album", albumArtist: artist, albumArtistID: artist,
            genre: genre, year: year, bpm: bpm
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

    @Test("Title samples stay small and the tempo needs half of the songs")
    func colour() throws {
        let many = (10..<40).map { track("\($0)", artist: "A", bpm: $0 < 25 ? 90 : 0) }
        let facts = try #require(PlaylistFacts(name: "Long", rows: many))
        #expect(facts.titles == ["10", "15", "20", "25", "30", "35"])
        #expect(facts.tempo == 90)
        #expect(try #require(PlaylistFacts(name: "Evening", rows: rows)).tempo == nil)
    }

    @Test("The digest stands in when no summary can be written")
    func digest() throws {
        let facts = try #require(PlaylistFacts(name: "Evening", rows: rows))
        #expect(facts.digest == "A, B, C · Ambient, Rock · 1998–2011")
    }

    @Test("The request leaves titles out when asked to")
    func cautiousRequest() throws {
        let facts = try #require(PlaylistFacts(name: "Evening", rows: rows))
        #expect(facts.prompt(language: "German", angle: .film).contains("Some song titles: 1; 2; 3; 4; 5"))
        #expect(!facts.prompt(language: "German", angle: .film, includesTitles: false).contains("Some song titles"))
    }

    @Test("The angle holds for a week and then changes")
    func angles() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let week: TimeInterval = 7 * 24 * 60 * 60
        let first = PlaylistAngle.angle(for: "playlist", on: start)
        #expect(PlaylistAngle.angle(for: "playlist", on: start + week - 1) == first)
        #expect(PlaylistAngle.angle(for: "playlist", on: start + week) != first)
    }

    @Test("Covers come from the most frequent albums, one each")
    func covers() throws {
        let songs = [("1", "x", "x2"), ("2", "x", "x1"), ("3", "y", "y1"), ("4", "z", "z1"), ("5", "w", "w1"), ("6", "w", "w1")]
        let rows = songs.map { id, album, cover in
            TrackRow(
                id: id, title: id, artist: "A", album: album, albumID: album, albumArtist: "A", albumArtistID: "A", coverArt: cover
            )
        }
        #expect(try #require(PlaylistFacts(name: "Covers", rows: rows)).coverIDs == ["w1", "x1", "y1"])
    }

    @Test("Only finished words show while the answer arrives")
    func finishedWords() {
        #expect(PlaylistSummaries.finishedWords(of: "“Neon") == nil)
        #expect(PlaylistSummaries.finishedWords(of: "“Neon rain on emp") == "Neon rain on")
    }

    @Test("Answers lose quotation marks and line breaks, long ones are dropped")
    func cleaning() {
        #expect(PlaylistSummaries.cleaned("“Calm music\nfor the evening.”") == "Calm music for the evening.")
        #expect(PlaylistSummaries.cleaned(" \n") == nil)
        #expect(PlaylistSummaries.cleaned(String(repeating: "a", count: 300)) == nil)
    }
}
