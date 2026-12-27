import Foundation
import LibraryStore

public nonisolated struct PlaylistFacts: Sendable, Equatable {
    let name: String
    let songCount: Int
    let artists: [String]
    let genres: [String]
    let moods: [TrackMood]
    let years: ClosedRange<Int>?

    init?(name: String, rows: [TrackRow]) {
        guard rows.count >= Self.minimumSongs else { return nil }
        self.name = name
        songCount = rows.count
        artists = Self.ranked(rows.map(\.artist), limit: Self.artistLimit)
        genres = Self.ranked(rows.flatMap(\.genreList), limit: Self.genreLimit)
        let found = rows.flatMap { Array(TrackMood.moods(of: $0.genreList + $0.moodList, bpm: $0.bpm)) }
        let common = Set(TrackMood.allCases.filter { mood in found.count { $0 == mood } * Self.moodShare >= rows.count })
        moods = Self.ranked(found.map(\.rawValue), limit: Self.moodLimit).compactMap(TrackMood.init).filter(common.contains)
        let known = rows.map(\.year).filter { $0 > 0 }.sorted()
        years = known.isEmpty ? nil : known[0]...known[known.count - 1]
    }

    @concurrent
    public static func make(name: String, rows: [TrackRow]) async -> PlaylistFacts? {
        PlaylistFacts(name: name, rows: rows)
    }

    func prompt(language: String) -> String {
        var lines = ["Language: \(language)", "Playlist: \(name)", "Songs: \(songCount)"]
        if !artists.isEmpty { lines.append("Most frequent artists: \(artists.joined(separator: ", "))") }
        if !genres.isEmpty { lines.append("Genres: \(genres.joined(separator: ", "))") }
        if !moods.isEmpty { lines.append("Moods: \(moods.map(\.rawValue).joined(separator: ", "))") }
        if let years {
            lines.append(years.count == 1 ? "Year: \(years.lowerBound)" : "Years: \(years.lowerBound) to \(years.upperBound)")
        }
        return lines.joined(separator: "\n")
    }

    private static func ranked(_ values: [String], limit: Int) -> [String] {
        let counts = Dictionary(values.filter { !$0.isEmpty }.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(limit).map(\.key)
    }

    private static let minimumSongs = 5
    private static let artistLimit = 4
    private static let genreLimit = 3
    private static let moodLimit = 2
    private static let moodShare = 4
}
