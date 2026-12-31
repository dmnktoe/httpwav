#if os(watchOS)
import Foundation
import WatchLink

enum WatchCopy {
    static var library: String { String(localized: "Library", bundle: .module) }
    static var nowPlaying: String { String(localized: "Now Playing", bundle: .module) }
    static var notPlaying: String { String(localized: "Not Playing", bundle: .module) }
    static var recentlyPlayed: String { String(localized: "Recently Played", bundle: .module) }
    static var madeForYou: String { String(localized: "Made for You", bundle: .module) }
    static var playlists: String { String(localized: "Playlists", bundle: .module) }
    static var radio: String { String(localized: "Radio", bundle: .module) }
    static var live: String { String(localized: "Live", bundle: .module) }
    static var upNext: String { String(localized: "Up Next", bundle: .module) }
    static var noUpcomingSongs: String { String(localized: "No Upcoming Songs", bundle: .module) }
    static var noSongs: String { String(localized: "No Songs", bundle: .module) }

    static var play: String { String(localized: "Play", bundle: .module) }
    static var pause: String { String(localized: "Pause", bundle: .module) }
    static var next: String { String(localized: "Next", bundle: .module) }
    static var previous: String { String(localized: "Previous", bundle: .module) }
    static var nextStation: String { String(localized: "Next Station", bundle: .module) }
    static var previousStation: String { String(localized: "Previous Station", bundle: .module) }
    static var shuffle: String { String(localized: "Shuffle", bundle: .module) }
    static var repeatOff: String { String(localized: "Repeat: Off", bundle: .module) }
    static var repeatAll: String { String(localized: "Repeat: All", bundle: .module) }
    static var repeatOne: String { String(localized: "Repeat: One", bundle: .module) }
    static var addToFavorites: String { String(localized: "Add to Favorites", bundle: .module) }
    static var removeFromFavorites: String { String(localized: "Remove from Favorites", bundle: .module) }
    static var volume: String { String(localized: "Volume", bundle: .module) }
    static var tryAgain: String { String(localized: "Try Again", bundle: .module) }

    static var notConnected: String { String(localized: "iPhone Not Connected", bundle: .module) }
    static var notConnectedHint: String {
        String(localized: "Music plays on your iPhone. Bring it close to control it.", bundle: .module)
    }
    static var welcome: String { String(localized: "Welcome to httpwav", bundle: .module) }
    static var controlTitle: String { String(localized: "Control Your iPhone", bundle: .module) }
    static var controlHint: String {
        String(localized: "See what’s playing and choose the next album.", bundle: .module)
    }
    static var keepHint: String {
        String(localized: "Listen to your playlists without the iPhone.", bundle: .module)
    }
    static var signInHere: String {
        String(localized: "No iPhone nearby? Sign in to your server here.", bundle: .module)
    }
    static var openOnPhone: String {
        String(localized: "Open httpwav on your iPhone to get started.", bundle: .module)
    }
    static var signInOnPhone: String {
        String(localized: "Sign in to your server in httpwav on your iPhone.", bundle: .module)
    }
    static var playsHereHint: String { String(localized: "Music plays on this watch.", bundle: .module) }
    static var signIn: String { String(localized: "Sign In", bundle: .module) }
    static var signOut: String { String(localized: "Sign Out", bundle: .module) }
    static var signOutMessage: String {
        String(localized: "The songs kept on this watch are removed.", bundle: .module)
    }
    static var server: String { String(localized: "Server", bundle: .module) }
    static var username: String { String(localized: "Username", bundle: .module) }
    static var password: String { String(localized: "Password", bundle: .module) }
    static var emptyLibrary: String {
        String(localized: "Your library appears here after the first sync.", bundle: .module)
    }
    static var chooseMusic: String {
        String(localized: "Choose something from your library.", bundle: .module)
    }
    static var couldNotLoad: String { String(localized: "Couldn’t Load", bundle: .module) }

    static func songs(_ count: Int) -> String {
        String(localized: "\(count) songs", bundle: .module)
    }

    static var keepOnWatch: String { String(localized: "Keep on Watch", bundle: .module) }
    static var onThisWatch: String { String(localized: "On This Watch", bundle: .module) }
    static var removeFromWatch: String { String(localized: "Remove from Watch", bundle: .module) }

    static func size(_ bytes: Int) -> String {
        Int64(bytes).formatted(.byteCount(style: .file))
    }

    static func kept(_ progress: WatchShelf.Progress, isConnected: Bool) -> String {
        if progress.isComplete { return size(progress.bytes) }
        guard isConnected || progress.stored > 0 else { return String(localized: "Waiting for iPhone", bundle: .module) }
        return String(localized: "\(progress.stored) of \(progress.total) songs", bundle: .module)
    }

    static func more(_ count: Int) -> String {
        String(localized: "… and \(count) more", bundle: .module)
    }

    static func title(_ list: WatchSmartList) -> String {
        switch list {
        case .favorites: String(localized: "Favorites", bundle: .module)
        case .recentlyAdded: String(localized: "Recently Added", bundle: .module)
        case .recentlyPlayed: String(localized: "Recently Played", bundle: .module)
        case .mostPlayed: String(localized: "Most Played", bundle: .module)
        case .topRated: String(localized: "Top Rated", bundle: .module)
        }
    }

    static func systemImage(_ list: WatchSmartList) -> String {
        switch list {
        case .favorites: "heart.fill"
        case .recentlyAdded: "plus.circle.fill"
        case .recentlyPlayed: "clock.arrow.circlepath"
        case .mostPlayed: "chart.bar.fill"
        case .topRated: "star.fill"
        }
    }

    static func repeatTitle(_ mode: WatchPlayer.RepeatMode) -> String {
        switch mode {
        case .off: repeatOff
        case .all: repeatAll
        case .one: repeatOne
        }
    }
}
#endif
