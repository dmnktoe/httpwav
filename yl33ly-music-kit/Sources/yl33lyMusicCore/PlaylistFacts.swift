import Foundation
import LibraryStore

public nonisolated struct PlaylistFacts: Sendable, Equatable {
    let name: String
    let songCount: Int
    let artists: [String]
    let genres: [String]
    let moods: [TrackMood]
    let years: ClosedRange<Int>?
    let titles: [String]
    let tempo: Int?
    let coverIDs: [String]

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
        titles = Self.sampled(Set(rows.map(\.title)).filter { !$0.isEmpty }.sorted(), limit: Self.titleLimit)
        let tempos = rows.map(\.bpm).filter { $0 > 0 }.sorted()
        tempo = tempos.count * 2 >= rows.count ? tempos[tempos.count / 2] : nil
        coverIDs = Self.covers(of: rows)
    }

    @concurrent
    public static func make(name: String, rows: [TrackRow]) async -> PlaylistFacts? {
        PlaylistFacts(name: name, rows: rows)
    }

    var digest: String {
        var parts = [artists.prefix(Self.digestArtistLimit).joined(separator: ", "), genres.joined(separator: ", ")]
        if let years {
            parts.append(years.count == 1 ? String(years.lowerBound) : "\(years.lowerBound)–\(years.upperBound)")
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    func prompt(language: String, angle: PlaylistAngle, includesTitles: Bool = true) -> String {
        var lines = ["Language: \(language)", "Angle: \(angle.rawValue)", "Playlist: \(name)", "Songs: \(songCount)"]
        if !artists.isEmpty { lines.append("Most frequent artists: \(artists.joined(separator: ", "))") }
        if !genres.isEmpty { lines.append("Genres: \(genres.joined(separator: ", "))") }
        if !moods.isEmpty { lines.append("Moods: \(moods.map(\.rawValue).joined(separator: ", "))") }
        if let years {
            lines.append(years.count == 1 ? "Year: \(years.lowerBound)" : "Years: \(years.lowerBound) to \(years.upperBound)")
        }
        if let tempo { lines.append("Typical tempo: \(tempo) beats per minute") }
        if includesTitles, !titles.isEmpty { lines.append("Some song titles: \(titles.joined(separator: "; "))") }
        return lines.joined(separator: "\n")
    }

    private static func ranked(_ values: [String], limit: Int) -> [String] {
        let counts = Dictionary(values.filter { !$0.isEmpty }.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(limit).map(\.key)
    }

    private static func covers(of rows: [TrackRow]) -> [String] {
        let albums = Dictionary(grouping: rows.filter { $0.coverArt?.isEmpty == false }) { $0.albumID ?? $0.album }
        let ranked = albums.sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }
        var ids: [String] = []
        for album in ranked {
            guard ids.count < coverLimit else { break }
            guard let id = album.value.compactMap(\.coverArt).min(), !ids.contains(id) else { continue }
            ids.append(id)
        }
        return ids
    }

    private static func sampled(_ values: [String], limit: Int) -> [String] {
        guard values.count > limit else { return values }
        return (0..<limit).map { values[$0 * values.count / limit] }
    }

    static let minimumSongs = 5
    private static let artistLimit = 4
    private static let genreLimit = 3
    private static let titleLimit = 6
    private static let coverLimit = 3
    private static let digestArtistLimit = 3
    private static let moodLimit = 2
    private static let moodShare = 4
}
