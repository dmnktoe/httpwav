#if os(iOS)
import AppIntents
import NowPlayingShare
import SwiftUI
import WidgetKit

public struct PlaybackControls: WidgetBundle {
    public init() {}

    public var body: some Widget {
        ShuffleFavoritesControl()
        CurrentMixControl()
        ContinueListeningControl()
        PlayPauseControl()
    }
}

struct ShuffleFavoritesControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NowPlayingShare.Kind.shuffleFavoritesControl) {
            ControlWidgetButton(action: ShuffleFavoritesIntent()) {
                Label(String(localized: "Shuffle Favorites", bundle: .module), systemImage: "heart.fill")
            }
        }
        .displayName(ControlText.resource("Shuffle Favorites"))
        .description(ControlText.resource("Plays your favorite songs in random order."))
    }
}

struct CurrentMixControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NowPlayingShare.Kind.currentMixControl) {
            ControlWidgetButton(action: PlayCurrentMixIntent()) {
                Label(String(localized: "Mix for Now", bundle: .module), systemImage: "sparkles")
            }
        }
        .displayName(ControlText.resource("Mix for Now"))
        .description(ControlText.resource("Plays the mix that fits the time of day."))
    }
}

struct ContinueListeningControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NowPlayingShare.Kind.continueListeningControl) {
            ControlWidgetButton(action: ResumePlaybackIntent()) {
                Label(String(localized: "Continue Listening", bundle: .module), systemImage: "play.circle.fill")
            }
        }
        .displayName(ControlText.resource("Continue Listening"))
        .description(ControlText.resource("Continues where you stopped."))
    }
}

struct PlayPauseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: NowPlayingShare.Kind.playPauseControl) {
            ControlWidgetButton(action: TogglePlaybackIntent()) {
                Label(String(localized: "Play or Pause", bundle: .module), systemImage: "playpause.fill")
            }
        }
        .displayName(ControlText.resource("Play or Pause"))
        .description(ControlText.resource("Starts or pauses the music."))
    }
}

private enum ControlText {
    static func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}
#endif
