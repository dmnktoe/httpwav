#if os(iOS)
import AppIntents
import LibraryStore
import NowPlayingShare
import yl33lyMusicCore

public struct MobileIntents: AppIntentsPackage {}

public struct ShuffleFavoritesShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Shuffle Favorites"

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        try await ShortcutPlayback.run(.shuffleFavorites, needs: BuiltInSmartListRules.favorites(in: session.content.tracks))
        return .result()
    }
}

public struct PlayCurrentMixShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play the Mix for Now"

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        guard let mix = MixShelf.featured(ShortcutLibrary.playlists(in: session)) else { throw ShortcutError.nothingToPlay }
        try await ShortcutPlayback.run(.playMix(mix.id), needs: mix.playlist.trackIDs)
        return .result()
    }
}

public struct ContinueListeningShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Continue Listening"

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        let isPlaying = session.radio.isActive ? session.radio.isPlaying : session.playback.isPlaying
        if !isPlaying { await PlaybackRemote.handler?(.togglePlayPause) }
        return .result()
    }
}

public struct PlayPauseShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play or Pause"

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        _ = try await ShortcutLibrary.session()
        await PlaybackRemote.handler?(.togglePlayPause)
        return .result()
    }
}

public struct NextSongShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Next Song"

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        _ = try await ShortcutLibrary.session()
        await PlaybackRemote.handler?(.next)
        return .result()
    }
}

public struct PlayAlbumShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Album"

    @Parameter(title: "Album")
    public var album: AlbumEntity

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        try await ShortcutPlayback.run(.playAlbum(album.id), needs: session.playback.albumTrackIDs(album.id))
        return .result()
    }
}

public struct PlayArtistShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Shuffle Artist"

    @Parameter(title: "Artist")
    public var artist: ArtistEntity

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let session = try await ShortcutLibrary.session()
        let trackIDs = session.content.tracks.filter { $0.albumArtistKey == artist.id }.map(\.id)
        guard !trackIDs.isEmpty else { throw ShortcutError.nothingToPlay }
        session.playback.playShuffled(trackIDs)
        return .result()
    }
}

public struct PlayPlaylistShortcut: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Playlist"

    @Parameter(title: "Playlist")
    public var playlist: PlaylistEntity

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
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
#endif
