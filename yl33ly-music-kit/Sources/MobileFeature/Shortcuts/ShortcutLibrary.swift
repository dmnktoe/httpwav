#if os(iOS)
import Foundation
import LibraryStore
import SwiftData
import yl33lyMusicCore

enum ShortcutLibrary {
    static weak var app: AppModel?
    static var didChange: (() -> Void)?

    static func session() async throws -> AppModel.Session {
        guard let app else { throw ShortcutError.libraryUnavailable }
        await app.start()
        if let session = await WidgetCommands.loadedSession(app) { return session }
        throw app.stage == .needsSetup ? ShortcutError.signedOut : ShortcutError.libraryUnavailable
    }

    static func playlists(in session: AppModel.Session) -> [PlaylistsModel.Summary] {
        guard session.playlists.all.isEmpty else { return session.playlists.all }
        let stored = FetchDescriptor<LibraryPlaylist>(sortBy: [SortDescriptor(\.sortName)])
        let playlists = (try? session.library.container.mainContext.fetch(stored)) ?? []
        return playlists.map {
            PlaylistsModel.Summary(
                id: $0.id, name: $0.name, isReadOnly: $0.isReadOnly, trackIDs: $0.trackIDs, mix: ServerMix(comment: $0.comment)
            )
        }
    }

    static func search(_ text: String) async throws -> LibrarySearch.Results {
        let session = try await session()
        return await LibrarySearch.run(
            text, tracks: session.content.tracks, albums: session.content.albums,
            playlists: playlists(in: session).map { LibrarySearch.Playlist(id: $0.id, name: $0.name) }
        )
    }
}

nonisolated enum ShortcutError: Error, CustomLocalizedStringResourceConvertible {
    case signedOut
    case libraryUnavailable
    case nothingToPlay

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .signedOut: "Open yl33ly Music and sign in first."
        case .libraryUnavailable: "The library couldn’t be loaded. Open yl33ly Music and try again."
        case .nothingToPlay: "There are no songs to play."
        }
    }
}
#endif
