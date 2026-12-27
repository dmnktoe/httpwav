import Foundation
import FoundationModels
import LibraryStore
import OSLog

public final class PlaylistSummaries {
    nonisolated struct Entry: Codable, Sendable {
        var prompt: String
        var text: String
    }

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "PlaylistSummaries")

    private let file: URL
    private var entries: [String: Entry]

    init(location: LibraryLocation) {
        file = location.supportDirectory.appending(path: "playlist-summaries.json")
        entries = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }

    public static var isSupported: Bool {
        if case .unavailable(.deviceNotEligible) = SystemLanguageModel.default.availability { return false }
        return SystemLanguageModel.default.supportsLocale(Locale(identifier: languageCode))
    }

    public func summary(of playlistID: String, facts: PlaylistFacts) async -> String? {
        let prompt = facts.prompt(language: Self.languageName)
        if let entry = entries[playlistID], entry.prompt == prompt { return entry.text }
        guard Self.isSupported, SystemLanguageModel.default.isAvailable else { return nil }
        do {
            let session = LanguageModelSession(instructions: { Self.instructions })
            let response = try await session.respond(to: prompt)
            guard !Task.isCancelled, let text = Self.cleaned(response.content) else { return nil }
            entries[playlistID] = Entry(prompt: prompt, text: text)
            try JSONEncoder().encode(entries).write(to: file, options: .atomic)
            return text
        } catch {
            if !Task.isCancelled {
                Self.log.error("Playlist not summarized: \(String(describing: error), privacy: .private)")
            }
            return nil
        }
    }

    nonisolated static func cleaned(_ answer: String) -> String? {
        let text = answer.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”„«» "))
        return text.isEmpty || text.count > longestText ? nil : text
    }

    private static var languageCode: String { Bundle.main.preferredLocalizations.first ?? "en" }

    private static var languageName: String {
        Locale(identifier: "en").localizedString(forIdentifier: languageCode) ?? "English"
    }

    private static let instructions = """
        You describe a playlist in a music app in one short sentence of at most 20 words. \
        Use only the facts you are given and never invent songs, artists or genres. \
        Name what holds the music together, such as its sound, its era or one or two artists. \
        Don't repeat the name of the playlist or the number of songs. \
        Write plain text without quotation marks, in the language named in the request.
        """

    private nonisolated static let longestText = 240
}
