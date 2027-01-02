import Foundation

struct DemoAlbum: Equatable, Sendable {
    let id: String
    let genre: String

    static let all = [
        DemoAlbum(id: "slow-bloom", genre: "Pop"),
        DemoAlbum(id: "midnight-tokens", genre: "Electronic"),
        DemoAlbum(id: "letters-north", genre: "Folk"),
        DemoAlbum(id: "hotel-stationery", genre: "R&B"),
        DemoAlbum(id: "salt-and-neon", genre: "Rock"),
        DemoAlbum(id: "tidal-memory", genre: "Ambient"),
        DemoAlbum(id: "rooftop-season", genre: "House"),
        DemoAlbum(id: "kitchen-table", genre: "Hip-Hop"),
        DemoAlbum(id: "corner-table", genre: "Jazz"),
        DemoAlbum(id: "postcards", genre: "Pop"),
        DemoAlbum(id: "first-light", genre: "Soul"),
        DemoAlbum(id: "glasshouse", genre: "Electronic"),
        DemoAlbum(id: "tape-garden", genre: "Pop"),
        DemoAlbum(id: "downhill", genre: "Electronic"),
        DemoAlbum(id: "railway", genre: "Folk"),
        DemoAlbum(id: "string-hallway", genre: "R&B"),
        DemoAlbum(id: "wide-ends", genre: "Rock"),
        DemoAlbum(id: "snow-ferries", genre: "Ambient"),
        DemoAlbum(id: "till-morning", genre: "House"),
        DemoAlbum(id: "voicemails", genre: "Hip-Hop"),
        DemoAlbum(id: "seven-piece", genre: "Soul"),
        DemoAlbum(id: "platform-zero", genre: "Ambient"),
        DemoAlbum(id: "swim-club", genre: "Pop"),
        DemoAlbum(id: "three-mics", genre: "Jazz"),
        DemoAlbum(id: "golden-hour", genre: "Pop"),
        DemoAlbum(id: "after-hours", genre: "Electronic"),
        DemoAlbum(id: "peach-fade", genre: "Pop"),
        DemoAlbum(id: "cloud-survey", genre: "Folk"),
    ]

    struct Shelf: Equatable, Sendable {
        let genre: String
        let albums: [Int]
    }

    static let shelves: [Shelf] = {
        var genres: [String] = []
        for album in all where !genres.contains(album.genre) { genres.append(album.genre) }
        return genres
            .map { genre in Shelf(genre: genre, albums: all.indices.filter { all[$0].genre == genre }) }
            .enumerated()
            .sorted { ($1.element.albums.count, $0.offset) < ($0.element.albums.count, $1.offset) }
            .map(\.element)
    }()

    static let songs = ["Golden Static", "Slow Bloom"]
}
