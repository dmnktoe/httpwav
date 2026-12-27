nonisolated struct OfflineListSongs: Equatable, Sendable {
    private(set) var ids: Set<String>

    init(ids: Set<String> = []) {
        self.ids = ids
    }

    mutating func update(wanted: Set<String>, downloaded: Set<String>) -> Set<String> {
        let left = ids.subtracting(wanted)
        ids.formIntersection(wanted)
        ids.formUnion(wanted.subtracting(downloaded))
        return left
    }

    mutating func forget(_ trackIDs: Set<String>) {
        ids.subtract(trackIDs)
    }
}
