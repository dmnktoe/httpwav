import Foundation

public nonisolated struct SpotlightLink: Hashable, Sendable {
    public enum Kind: String, Sendable {
        case album, artist, playlist
    }

    public let serverID: String
    public let kind: Kind
    public let itemID: String

    public init(serverID: String, kind: Kind, itemID: String) {
        self.serverID = serverID
        self.kind = kind
        self.itemID = itemID
    }

    public init?(identifier: String) {
        let parts = identifier.split(separator: "/", maxSplits: 2).map(String.init)
        guard parts.count == 3, let kind = Kind(rawValue: parts[1]) else { return nil }
        self.init(serverID: parts[0], kind: kind, itemID: parts[2])
    }

    public var identifier: String { "\(serverID)/\(kind.rawValue)/\(itemID)" }
}

nonisolated struct SpotlightEntry: Hashable, Sendable {
    let link: SpotlightLink
    let title: String
    let subtitle: String
    let coverID: String?
    let hasCover: Bool

    var fingerprint: String {
        [title, subtitle, hasCover ? coverID ?? "" : ""].joined(separator: "\n")
    }

    static func changes(from known: [String: String], to entries: [SpotlightEntry]) -> (updated: [SpotlightEntry], removed: [String]) {
        let current = Set(entries.map(\.link.identifier))
        return (
            entries.filter { known[$0.link.identifier] != $0.fingerprint },
            known.keys.filter { !current.contains($0) }.sorted()
        )
    }
}
