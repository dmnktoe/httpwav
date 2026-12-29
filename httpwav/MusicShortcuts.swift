import AppIntents
import MobileFeature

struct AppIntentsList: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [MobileIntents.self] }
}

struct MusicShortcuts: AppShortcutsProvider {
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
