#if os(iOS)
import AppIntents
import LibraryStore
import NowPlayingShare
import yl33lyMusicCore

nonisolated struct ShuffleFavoritesShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Shuffle Favorites"

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        try await ShortcutPlayback.run(.shuffleFavorites, needs: BuiltInSmartListRules.favorites(in: session.content.tracks))
        return .result()
    }
}

nonisolated struct PlayCurrentMixShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play the Mix for Now"

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        guard let mix = MixShelf.featured(ShortcutLibrary.playlists(in: session)) else { throw ShortcutError.nothingToPlay }
        try await ShortcutPlayback.run(.playMix(mix.id), needs: mix.playlist.trackIDs)
        return .result()
    }
}

nonisolated struct ContinueListeningShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Continue Listening"

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        let isPlaying = session.radio.isActive ? session.radio.isPlaying : session.playback.isPlaying
        if !isPlaying { await PlaybackRemote.handler?(.togglePlayPause) }
        return .result()
    }
}

nonisolated struct PlayPauseShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play or Pause"

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = try await ShortcutLibrary.session()
        await PlaybackRemote.handler?(.togglePlayPause)
        return .result()
    }
}

nonisolated struct NextSongShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Next Song"

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = try await ShortcutLibrary.session()
        await PlaybackRemote.handler?(.next)
        return .result()
    }
}

nonisolated struct PlayAlbumShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play Album"

    @Parameter(title: "Album")
    var album: AlbumEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        try await ShortcutPlayback.run(.playAlbum(album.id), needs: session.playback.albumTrackIDs(album.id))
        return .result()
    }
}

nonisolated struct PlayArtistShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Shuffle Artist"

    @Parameter(title: "Artist")
    var artist: ArtistEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        let trackIDs = session.content.tracks.filter { $0.albumArtistKey == artist.id }.map(\.id)
        guard !trackIDs.isEmpty else { throw ShortcutError.nothingToPlay }
        session.playback.playShuffled(trackIDs)
        return .result()
    }
}

nonisolated struct PlayPlaylistShortcut: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play Playlist"

    @Parameter(title: "Playlist")
    var playlist: PlaylistEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        let trackIDs = ShortcutLibrary.playlists(in: session).first { $0.id == playlist.id }?.trackIDs ?? []
        try await ShortcutPlayback.run(.playMix(playlist.id), needs: trackIDs)
        return .result()
    }
}

private enum ShortcutPlayback {
    static func run(_ command: PlaybackRemoteCommand, needs trackIDs: [String]) async throws {
        guard !trackIDs.isEmpty else { throw ShortcutError.nothingToPlay }
        await PlaybackRemote.handler?(command)
    }
}

nonisolated struct MusicShortcuts: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .blue

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ShuffleFavoritesShortcut(),
            phrases: ["Shuffle my favorites in \(.applicationName)", "Play my favorites in \(.applicationName)"],
            shortTitle: "Shuffle Favorites", systemImageName: "heart.fill"
        )
        AppShortcut(
            intent: PlayCurrentMixShortcut(),
            phrases: ["Play my mix in \(.applicationName)", "Play the mix for now in \(.applicationName)"],
            shortTitle: "Play the Mix for Now", systemImageName: "sparkles"
        )
        AppShortcut(
            intent: ContinueListeningShortcut(),
            phrases: ["Continue listening in \(.applicationName)", "Resume \(.applicationName)"],
            shortTitle: "Continue Listening", systemImageName: "play.circle.fill"
        )
        AppShortcut(
            intent: PlayPlaylistShortcut(),
            phrases: ["Play the playlist \(\.$playlist) in \(.applicationName)", "Play a playlist in \(.applicationName)"],
            shortTitle: "Play Playlist", systemImageName: "music.note.list"
        )
        AppShortcut(
            intent: PlayAlbumShortcut(),
            phrases: ["Play the album \(\.$album) in \(.applicationName)", "Play an album in \(.applicationName)"],
            shortTitle: "Play Album", systemImageName: "square.stack"
        )
        AppShortcut(
            intent: PlayArtistShortcut(),
            phrases: ["Shuffle the artist \(\.$artist) in \(.applicationName)", "Shuffle an artist in \(.applicationName)"],
            shortTitle: "Shuffle Artist", systemImageName: "music.microphone"
        )
        AppShortcut(
            intent: PlayPauseShortcut(),
            phrases: ["Play or pause \(.applicationName)"],
            shortTitle: "Play or Pause", systemImageName: "playpause.fill"
        )
        AppShortcut(
            intent: NextSongShortcut(),
            phrases: ["Next song in \(.applicationName)", "Skip this song in \(.applicationName)"],
            shortTitle: "Next Song", systemImageName: "forward.fill"
        )
    }
}
#endif
