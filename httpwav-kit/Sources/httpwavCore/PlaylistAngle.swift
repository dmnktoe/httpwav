import Foundation

nonisolated enum PlaylistAngle: String, CaseIterable, Sendable {
    case place = "a precise place and hour where this music belongs"
    case story = "the opening line of a short story set to this music"
    case film = "a film scene this music could play under"
    case contrast = "the tension or unlikely friendship between two of the artists or genres"
    case listener = "the moment in someone's day when they reach for this music"
    case weather = "the weather, light or colour this music feels like"
    case humour = "dry, affectionate humour about the taste behind this selection"

    static func angle(for playlistID: String, on date: Date) -> PlaylistAngle {
        let week = Int((date.timeIntervalSinceReferenceDate / secondsPerWeek).rounded(.down))
        let seed = playlistID.utf8.reduce(0) { ($0 * 31 + Int($1)) % 9973 }
        let index = (seed + week) % allCases.count
        return allCases[index < 0 ? index + allCases.count : index]
    }

    private static let secondsPerWeek: TimeInterval = 7 * 24 * 60 * 60
}
