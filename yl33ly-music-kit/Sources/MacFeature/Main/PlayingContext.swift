#if os(macOS)
import LibraryStore
import yl33lyMusicCore
import SwiftUI

struct PlayingContext: Equatable {
    let item: SidebarItem
    let title: String
    let systemImage: String

    static func current(in session: AppModel.Session, smartLists: SmartLists) -> PlayingContext? {
        let contexts = matches(in: session, smartLists: smartLists)
        let item = PlayingSource.current(
            among: contexts.map(\.source), started: session.playlists.startedItem, isRadioActive: session.radio.isActive
        )
        if item == .radio {
            return PlayingContext(item: .radio, title: LibrarySection.radio.title, systemImage: LibrarySection.radio.systemImage)
        }
        return contexts.first { $0.context.item == item }?.context
    }

    static func rememberStart(in session: AppModel.Session, smartLists: SmartLists) {
        let sources = matches(in: session, smartLists: smartLists).map(\.source)
        session.playlists.startedItem = PlayingSource.atStart(among: sources, selection: session.playlists.selection)
    }

    private static func matches(
        in session: AppModel.Session, smartLists: SmartLists
    ) -> [(context: PlayingContext, source: PlayingSource)] {
        let playback = session.playback
        let count = playback.sourceCount
        guard count > 0 else { return [] }
        var result: [(context: PlayingContext, source: PlayingSource)] = []
        func add(_ item: SidebarItem, _ title: String, _ systemImage: String, _ ids: [String]) {
            guard playback.isPlaying(fromAnyOrderOf: ids) else { return }
            result.append((
                PlayingContext(item: item, title: title, systemImage: systemImage),
                PlayingSource(item: item, hasSameOrder: playback.isPlaying(from: ids))
            ))
        }
        for playlist in session.playlists.all where playlist.trackIDs.count >= count {
            add(.playlist(playlist.id), playlist.name, "music.note.list", session.content.rows(for: playlist.trackIDs).map(\.id))
        }
        for definition in session.smartPlaylists.definitions {
            add(
                .smartPlaylist(definition.id), definition.name, SmartPlaylists.systemImage,
                session.smartPlaylists.trackIDs[definition.id] ?? []
            )
        }
        for list in SmartList.allCases {
            add(.smart(list), list.title, list.systemImage, smartLists.trackIDs[list] ?? [])
        }
        return result
    }

    static func open(in session: AppModel.Session, smartLists: SmartLists, pages: LibraryPageStack? = nil) {
        if let context = current(in: session, smartLists: smartLists) {
            if let pages {
                pages.visit(context.item)
            } else if session.playlists.selection == context.item {
                WindowState.shared.rootRequests += 1
            } else {
                session.playlists.selection = context.item
            }
        } else if let albumID = session.playback.track?.albumID {
            if let pages {
                pages.open(.album(albumID))
            } else {
                WindowState.shared.requestedPage = .album(albumID)
            }
        }
    }
}
#endif
