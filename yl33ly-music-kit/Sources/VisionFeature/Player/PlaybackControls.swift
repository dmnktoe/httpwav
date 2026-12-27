#if os(visionOS)
import DesignSystem
import SwiftUI
import Tokens
import yl33lyMusicCore

struct PlaybackScrubber: View {
    let playback: Playback

    @State private var target: TimeInterval?

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.interval)) { context in
            let duration = max(playback.duration, 1)
            let position = min(target ?? playback.position(at: context.date), duration)
            HStack(spacing: Spacing.m) {
                Text(verbatim: Formats.trackTime(seconds: Int(position)))
                Slider(value: Binding(get: { position }, set: { target = $0 }), in: 0...duration) {
                    Text("Playback Position")
                } onEditingChanged: { isEditing in
                    guard !isEditing, let destination = target else { return }
                    playback.seek(to: destination)
                    target = nil
                }
                .accessibilityValue(Text(verbatim: Formats.trackTime(seconds: Int(position))))
                Text(verbatim: Formats.trackTime(seconds: Int(duration)))
            }
            .font(.caption)
            .monospacedDigit()
        }
        .disabled(playback.track == nil)
    }

    private static let interval: TimeInterval = 0.5
}

struct TransportButtons: View {
    let playback: Playback

    var body: some View {
        HStack(spacing: Spacing.s) {
            Button("Previous", systemImage: "backward.fill") { playback.previous() }
            Button {
                playback.togglePlayPause()
            } label: {
                PlayPauseIcon(isPlaying: playback.isPlaying)
                    .font(.title2)
            }
            .controlSize(.large)
            .accessibilityLabel(playback.isPlaying ? Text("Pause") : Text("Play"))
            Button("Next", systemImage: "forward.fill") { playback.next() }
        }
        .labelStyle(.iconOnly)
        .disabled(playback.track == nil)
    }
}

struct PlaybackModeButtons: View {
    let playback: Playback

    var body: some View {
        HStack(spacing: Spacing.s) {
            Toggle("Shuffle", systemImage: "shuffle", isOn: Binding(
                get: { playback.isShuffled }, set: { playback.setShuffled($0) }
            ))
            Button("Repeat", systemImage: playback.repeatMode == .one ? "repeat.1" : "repeat") {
                playback.cycleRepeatMode()
            }
            .foregroundStyle(playback.repeatMode == .off ? .secondary : .primary)
            .accessibilityValue(repeatValue)
        }
        .toggleStyle(.button)
        .labelStyle(.iconOnly)
    }

    private var repeatValue: Text {
        switch playback.repeatMode {
        case .off: Text("Off")
        case .all: Text("All")
        case .one: Text("One")
        }
    }
}

struct FavoriteButton: View {
    let session: AppModel.Session

    var body: some View {
        if let id = session.playback.track?.id, let track = session.content.row(for: id) {
            Button(
                track.isStarred ? "Remove from Favorites" : "Add to Favorites",
                systemImage: track.isStarred ? "heart.fill" : "heart"
            ) {
                session.content.setStarred(!track.isStarred, for: [id])
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(track.isStarred ? AnyShapeStyle(Palette.favorite) : AnyShapeStyle(.primary))
        }
    }
}

struct NowPlayingTitle: View {
    let playback: Playback
    var alignment = HorizontalAlignment.leading

    var body: some View {
        VStack(alignment: alignment, spacing: Spacing.xxs) {
            if let track = playback.track {
                Text(verbatim: track.title)
                    .font(.headline)
                Text(verbatim: track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("Not Playing")
                    .font(.headline)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
#endif
