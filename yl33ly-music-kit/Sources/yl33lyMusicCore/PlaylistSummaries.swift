import CoreGraphics
import Foundation
import FoundationModels
import LibraryStore
import OSLog

public nonisolated enum PlaylistSummary: Sendable, Equatable {
    case loading
    case text(String)

    public var text: String? {
        if case .text(let text) = self { return text }
        return nil
    }
}

public final class PlaylistSummaries {
    nonisolated struct Entry: Codable, Sendable {
        var prompt: String
        var text: String
    }

    private static let log = Logger(subsystem: AppProfile.bundleID, category: "PlaylistSummaries")

    private let file: URL
    private let covers: CoverArtCache
    private var entries: [String: Entry]

    init(location: LibraryLocation, covers: CoverArtCache) {
        self.covers = covers
        file = location.supportDirectory.appending(path: "playlist-summaries.json")
        entries = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }

    public static var isSupported: Bool {
        if case .unavailable(.deviceNotEligible) = model.availability { return false }
        return model.supportsLocale(Locale(identifier: languageCode))
    }

    public func display(of playlistID: String, latest: String?, songCount: Int) -> PlaylistSummary? {
        guard songCount >= PlaylistFacts.minimumSongs else { return nil }
        if let text = latest ?? entries[playlistID]?.text { return .text(text) }
        return Self.isReady ? .loading : nil
    }

    public func summary(
        of playlistID: String, facts: PlaylistFacts, onProgress: (String) -> Void
    ) async -> String? {
        let angle = PlaylistAngle.angle(for: playlistID, on: .now)
        let prompt = facts.prompt(language: Self.languageName, angle: angle)
        if let entry = entries[playlistID], entry.prompt == prompt { return entry.text }
        guard Self.isReady else { return nil }
        let cautious = facts.prompt(language: Self.languageName, angle: angle, includesTitles: false)
        let images = await Self.images(of: facts.coverIDs, in: covers)
        let attempts: [(request: String, images: [CGImage])] = [(prompt, images), (cautious, [])]
        for attempt in attempts {
            guard !Task.isCancelled else { return nil }
            let text = await Self.answer(to: attempt.request, images: attempt.images, onProgress: onProgress)
            guard !Task.isCancelled else { return nil }
            guard let text else { continue }
            entries[playlistID] = Entry(prompt: prompt, text: text)
            save()
            return text
        }
        return entries[playlistID]?.text ?? facts.digest
    }

    private static func answer(
        to prompt: String, images: [CGImage], onProgress: (String) -> Void
    ) async -> String? {
        do {
            let session = LanguageModelSession(model: model, instructions: { instructions })
            let stream = session.streamResponse(options: options) {
                images.isEmpty ? prompt : "\(prompt)\n\(coverNote)"
                for image in images {
                    Attachment(image)
                }
            }
            var answer = ""
            for try await snapshot in stream {
                answer = snapshot.content
                guard answer.count <= longestAnswer else { return nil }
                if let words = finishedWords(of: answer) { onProgress(words) }
            }
            return cleaned(answer)
        } catch {
            if !Task.isCancelled {
                log.error("Playlist not summarized: \(String(describing: error), privacy: .private)")
            }
            return nil
        }
    }

    @concurrent
    private nonisolated static func images(of ids: [String], in covers: CoverArtCache) async -> [CGImage] {
        for id in ids {
            Task { _ = try? await covers.image(id: id, size: .grid) }
        }
        for _ in 0..<coverChecks {
            let isReady = ids.allSatisfy { covers.cachedImage(id: $0, size: .grid) != nil || covers.isStored(id: $0, size: .grid) }
            guard !isReady, !Task.isCancelled else { break }
            try? await Task.sleep(for: coverCheckInterval)
        }
        return ids.compactMap { covers.storedImage(id: $0, size: .grid) }
    }

    private func save() {
        do {
            try JSONEncoder().encode(entries).write(to: file, options: .atomic)
        } catch {
            Self.log.error("Playlist summaries not saved: \(String(describing: error), privacy: .private)")
        }
    }

    nonisolated static func finishedWords(of answer: String) -> String? {
        guard let end = answer.lastIndex(where: \.isWhitespace) else { return nil }
        return cleaned(String(answer[..<end]))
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

    private static var isReady: Bool { isSupported && model.isAvailable }

    private static let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

    private static let options = GenerationOptions(
        samplingMode: .random(probabilityThreshold: 0.92), temperature: 1, maximumResponseTokens: 120
    )

    private static let instructions = """
        You are a witty music journalist who writes the line under the title of a playlist. \
        Write exactly one sentence of at most 16 words, told from the angle named in the request. \
        Be concrete and sensory: one vivid image beats three adjectives. \
        Let the artists, genres, years, moods, tempo and song titles inspire the image. \
        You may name one artist, but never list several, and never quote a song title. \
        Imagery is yours to invent, facts are not: claim nothing about songs or artists beyond what you are given. \
        Never address the playlist itself, never repeat its name or the number of songs, and never state the angle. \
        Avoid advertising phrases such as "perfect for", "a mix of", "a blend of", "journey", "vibes" and "eclectic". \
        Write plain, natural text without quotation marks or emoji, in the language named in the request.
        """

    private static let coverNote = """
        The attached images are covers of albums in this playlist. \
        Let their colours, light and motifs shape the image in your sentence. \
        Don't mention covers or pictures, don't quote text on them and don't say who is shown.
        """

    private nonisolated static let longestText = 160
    private nonisolated static let longestAnswer = 200
    private nonisolated static let coverChecks = 15
    private nonisolated static let coverCheckInterval = Duration.milliseconds(200)
}
