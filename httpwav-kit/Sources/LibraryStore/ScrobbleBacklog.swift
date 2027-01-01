import Foundation
import NavidromeKit

public actor ScrobbleBacklog {
    public struct Entry: Codable, Sendable, Hashable {
        public var trackID: String
        public var playedAt: Date

        public init(trackID: String, playedAt: Date) {
            self.trackID = trackID
            self.playedAt = playedAt
        }
    }

    public static let capacity = 5000

    private let fileURL: URL
    private var entries: [Entry]
    private var isSending = false

    public init(location: LibraryLocation) {
        self.init(fileURL: Self.fileURL(for: location))
    }

    private static func fileURL(for location: LibraryLocation) -> URL {
        location.supportDirectory.appending(path: "scrobbles.json")
    }

    public init(fileURL: URL) {
        self.fileURL = fileURL
        entries = Self.load(fileURL)
    }

    public static func store(_ entry: Entry, for location: LibraryLocation) {
        let fileURL = fileURL(for: location)
        save(adding(entry, to: load(fileURL)), to: fileURL)
    }

    private static func load(_ fileURL: URL) -> [Entry] {
        (try? Data(contentsOf: fileURL)).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
    }

    private static func adding(_ entry: Entry, to entries: [Entry]) -> [Entry] {
        Array((entries + [entry]).suffix(capacity))
    }

    public var pending: [Entry] { entries }

    @discardableResult
    public func submit(trackID: String, playedAt: Date, using client: SubsonicClient) async -> Bool {
        add(trackID: trackID, playedAt: playedAt)
        return await flush(using: client)
    }

    public func add(trackID: String, playedAt: Date) {
        entries = Self.adding(Entry(trackID: trackID, playedAt: playedAt), to: entries)
        save()
    }

    @discardableResult
    public func flush(using client: SubsonicClient) async -> Bool {
        guard !isSending else { return false }
        isSending = true
        defer { isSending = false }

        while let entry = entries.first {
            do {
                try await client.scrobble(songID: entry.trackID, at: entry.playedAt, submission: true)
            } catch let error as NavidromeError {
                guard Self.rejectsEntry(error) else { return false }
            } catch {
                return false
            }
            if entries.first == entry { entries.removeFirst() }
            save()
        }
        return true
    }

    private static func rejectsEntry(_ error: NavidromeError) -> Bool {
        guard case .api(let failure) = error else { return false }
        return failure.kind == .notFound || failure.kind == .missingParameter
    }

    private func save() {
        Self.save(entries, to: fileURL)
    }

    private static func save(_ entries: [Entry], to fileURL: URL) {
        do {
            if entries.isEmpty {
                if FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) {
                    try FileManager.default.removeItem(at: fileURL)
                }
            } else {
                try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(entries).write(to: fileURL, options: .atomic)
            }
        } catch {
        }
    }
}

