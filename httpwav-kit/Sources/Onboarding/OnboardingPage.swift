#if !os(watchOS)
import SwiftUI

enum OnboardingPage: Int, CaseIterable {
    case welcome, library, smartPlaylists, playback, endlessMix, devices, signIn

    struct Highlight: Identifiable {
        let id: String
        let title: LocalizedStringKey

        init(_ systemImage: String, _ title: LocalizedStringKey) {
            id = systemImage
            self.title = title
        }
    }

    static let introduction = allCases.filter { $0 != .signIn }

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }
    var previous: OnboardingPage? { OnboardingPage(rawValue: rawValue - 1) }

    var formation: WaveFormation {
        switch self {
        case .welcome: .wave
        case .library: .covers
        case .smartPlaylists: .sorted
        case .playback: .gapless
        case .endlessMix: .endless
        case .devices: .devices
        case .signIn: .ring
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .welcome: "Welcome to\n**httpwav**"
        case .library: "Always at Hand"
        case .smartPlaylists: "Smart Playlists"
        case .playback: "Gapless Playback"
        case .endlessMix: "Endless Mix"
        case .devices: "Music That Moves with You"
        case .signIn: "Sign In"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .welcome: "Your music, from your own server."
        case .library: "Browse, sort and search without waiting, even when the server is out of reach."
        case .smartPlaylists: "You set the rules, httpwav finds the songs. Down to format and bit rate."
        case .playback: "Albums play without a break, with crossfade and ReplayGain if you like."
        case .endlessMix: "One song is enough. httpwav keeps adding similar ones from your library."
        case .devices: "Your iPhone controls the Mac in the same network and picks up the song where it is. The Apple Watch plays without either of them."
        case .signIn: "Sign in to your Navidrome server."
        }
    }

    #if os(macOS)
    private static var libraryHighlights: [Highlight] {
        [Highlight("square.on.square", "Duplicates"), Highlight("square.dashed", "Gaps")]
    }
    #else
    private static var libraryHighlights: [Highlight] {
        [Highlight("star", "Rating"), Highlight("guitars", "Genre"), Highlight("waveform", "Format")]
    }
    #endif

    var highlights: [Highlight] {
        switch self {
        case .welcome, .endlessMix, .devices, .signIn: []
        case .library: [Highlight("arrow.down.circle", "Downloads"), Highlight("server.rack", "Several Servers")]
        case .smartPlaylists: Self.libraryHighlights
        case .playback: [Highlight("slider.vertical.3", "Equalizer"), Highlight("quote.bubble", "Lyrics")]
        }
    }
}
#endif
