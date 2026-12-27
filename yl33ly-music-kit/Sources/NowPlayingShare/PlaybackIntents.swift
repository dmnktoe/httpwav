#if os(iOS) || os(watchOS)
import AppIntents

public enum PlaybackRemoteCommand: Sendable, Equatable {
    case togglePlayPause
    case resume
    case next
    case playAlbum(String)
    case playSong(String)
    case playMix(String)
    case playCurrentMix
    case shuffleFavorites
    case continueListening(String)
}

@MainActor
public enum PlaybackRemote {
    public static var handler: ((PlaybackRemoteCommand) async -> Void)?

    static func run(_ command: PlaybackRemoteCommand) async {
        await handler?(command)
    }
}

public struct TogglePlaybackIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play or Pause"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.togglePlayPause)
        return .result()
    }
}

public struct ResumePlaybackIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Continue Listening"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.resume)
        return .result()
    }
}

public struct NextTrackIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Next Song"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.next)
        return .result()
    }
}

public struct PlayAlbumIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Album"
    public static let isDiscoverable = false

    @Parameter(title: "Album")
    public var albumID: String

    public init() {}

    public init(albumID: String) {
        self.albumID = albumID
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.playAlbum(albumID))
        return .result()
    }
}

public struct PlaySongIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Song"
    public static let isDiscoverable = false

    @Parameter(title: "Song")
    public var songID: String

    public init() {}

    public init(songID: String) {
        self.songID = songID
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.playSong(songID))
        return .result()
    }
}

public struct PlayMixIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Mix"
    public static let isDiscoverable = false

    @Parameter(title: "Playlist")
    public var playlistID: String

    public init() {}

    public init(playlistID: String) {
        self.playlistID = playlistID
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.playMix(playlistID))
        return .result()
    }
}

public struct PlayCurrentMixIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play the Mix for Now"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.playCurrentMix)
        return .result()
    }
}

public struct ShuffleFavoritesIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Shuffle Favorites"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.shuffleFavorites)
        return .result()
    }
}

public struct ContinueListeningIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Continue Listening"
    public static let isDiscoverable = false

    @Parameter(title: "Album")
    public var albumID: String

    public init() {}

    public init(albumID: String) {
        self.albumID = albumID
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        await PlaybackRemote.run(.continueListening(albumID))
        return .result()
    }
}
#endif
