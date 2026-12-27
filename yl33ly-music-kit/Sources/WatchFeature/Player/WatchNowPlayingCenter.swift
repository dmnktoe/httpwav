#if os(watchOS)
import Foundation
import MediaPlayer
import UIKit
import WatchLink

final class WatchNowPlayingCenter {
    nonisolated enum Command: Sendable {
        case play, pause, toggle, next, previous
        case seek(TimeInterval)
    }

    private nonisolated struct Registration {
        let command: MPRemoteCommand
        let target: Any
    }

    private var registrations: [Registration]

    init(handler: @escaping @MainActor @Sendable (Command) -> Void) {
        registrations = Self.register(handler)
    }

    func unregister() {
        for registration in registrations {
            registration.command.removeTarget(registration.target)
        }
        registrations = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func update(_ player: WatchPlayer, artwork: UIImage?) {
        guard let item = player.item else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: item.title,
            MPMediaItemPropertyArtist: item.subtitle,
            MPMediaItemPropertyPlaybackDuration: item.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player.position.seconds,
            MPNowPlayingInfoPropertyPlaybackRate: player.position.rate,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if let artwork { info[MPMediaItemPropertyArtwork] = Self.makeArtwork(artwork) }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private nonisolated static func register(_ handler: @escaping @MainActor @Sendable (Command) -> Void) -> [Registration] {
        let center = MPRemoteCommandCenter.shared()
        func add(_ command: MPRemoteCommand, _ make: @escaping @Sendable (MPRemoteCommandEvent) -> Command?) -> Registration {
            command.isEnabled = true
            let target = command.addTarget { event in
                guard let value = make(event) else { return .commandFailed }
                Task { @MainActor in handler(value) }
                return .success
            }
            return Registration(command: command, target: target)
        }
        return [
            add(center.playCommand) { _ in .play },
            add(center.pauseCommand) { _ in .pause },
            add(center.togglePlayPauseCommand) { _ in .toggle },
            add(center.nextTrackCommand) { _ in .next },
            add(center.previousTrackCommand) { _ in .previous },
            add(center.changePlaybackPositionCommand) { event in
                (event as? MPChangePlaybackPositionCommandEvent).map { .seek($0.positionTime) }
            },
        ]
    }
}
#endif
