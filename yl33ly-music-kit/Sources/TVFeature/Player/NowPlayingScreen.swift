#if os(tvOS)
import AudioEngine
import DesignSystem
import LibraryStore
import yl33lyMusicCore
import SwiftUI
import Tokens

struct NowPlayingScreen: View {
    let session: AppModel.Session

    var body: some View {
        Group {
            if session.radio.isActive {
                RadioStage(radio: session.radio)
            } else if let track = session.playback.track {
                TrackStage(session: session, track: track)
            } else {
                ContentUnavailableView("Not Playing", systemImage: "music.note")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { backdrop }
        .environment(\.colorScheme, .dark)
    }

    private var backdrop: some View {
        Color.black
            .overlay {
                if !session.radio.isActive, session.playback.track != nil {
                    CoverView(id: session.playback.coverID, size: .grid, covers: session.covers)
                        .scaleEffect(Self.backdropScale)
                        .blur(radius: Self.backdropBlur)
                        .opacity(Self.backdropOpacity)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    private static let backdropScale: CGFloat = 2.2
    private static let backdropBlur: CGFloat = 90
    private static let backdropOpacity = 0.5
}

private struct TrackStage: View {
    let session: AppModel.Session
    let track: TrackRow

    @State private var panel: Panel?
    @FocusState private var isPlayFocused: Bool

    private enum Panel: Hashable {
        case lyrics, queue
    }

    private var playback: Playback { session.playback }
    private var isStarred: Bool { session.content.row(for: track.id)?.isStarred ?? track.isStarred }

    var body: some View {
        HStack(spacing: TVMetric.sectionGap) {
            VStack(spacing: Spacing.xl) {
                CoverView(id: track.coverArt, size: .large, covers: session.covers)
                    .frame(width: TVMetric.playerCover, height: TVMetric.playerCover)
                    .cardArtwork()
                    .elevation(.artwork)
                titles
                PlaybackProgress(playback: playback)
                transport
                options
            }
            .frame(width: TVMetric.playerColumn)
            .focusSection()
            if let panel {
                Group {
                    switch panel {
                    case .lyrics: LyricsPanel(session: session)
                    case .queue: QueuePanel(session: session)
                    }
                }
                .frame(width: TVMetric.playerPanel)
                .frame(maxHeight: .infinity)
                .focusSection()
                .transition(.opacity)
            }
        }
        .defaultFocus($isPlayFocused, true)
        .onExitCommand(perform: panel == nil ? nil : { toggle(nil) })
    }

    private var titles: some View {
        VStack(spacing: Spacing.xs) {
            Text(verbatim: track.title)
                .headlineText(size: TextSize.headline)
            Text(verbatim: [track.artist, track.album].filter { !$0.isEmpty }.joined(separator: " — "))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var transport: some View {
        HStack(spacing: Spacing.xl) {
            Button("Previous", systemImage: "backward.fill") { playback.previous() }
            Button("Skip Back 10 Seconds", systemImage: "10.arrow.trianglehead.counterclockwise") { skip(by: -Self.skipInterval) }
            Button(playback.isPlaying ? "Pause" : "Play", systemImage: playback.isPlaying ? "pause.fill" : "play.fill") {
                playback.togglePlayPause()
            }
            .focused($isPlayFocused)
            Button("Skip Forward 10 Seconds", systemImage: "10.arrow.trianglehead.clockwise") { skip(by: Self.skipInterval) }
            Button("Next Song", systemImage: "forward.fill") { playback.next() }
        }
        .playerButtons()
    }

    private var options: some View {
        HStack(spacing: Spacing.xl) {
            Button("Shuffle", systemImage: playback.isShuffled ? "shuffle.circle.fill" : "shuffle") {
                playback.setShuffled(!playback.isShuffled)
            }
            .accessibilityAddTraits(playback.isShuffled ? .isSelected : [])
            Button("Repeat", systemImage: repeatSymbol) { playback.cycleRepeatMode() }
                .accessibilityAddTraits(playback.repeatMode == .off ? [] : .isSelected)
            Button(isStarred ? "Remove from Favorites" : "Add to Favorites", systemImage: isStarred ? "heart.fill" : "heart") {
                session.content.setStarred(!isStarred, for: [track.id])
            }
            Button(
                panel == .lyrics ? "Hide Lyrics" : "Show Lyrics",
                systemImage: panel == .lyrics ? "quote.bubble.fill" : "quote.bubble"
            ) { toggle(.lyrics) }
            Button("Up Next", systemImage: panel == .queue ? "list.bullet.circle.fill" : "list.bullet") { toggle(.queue) }
                .accessibilityAddTraits(panel == .queue ? .isSelected : [])
        }
        .playerButtons()
    }

    private var repeatSymbol: String {
        switch playback.repeatMode {
        case .off: "repeat"
        case .all: "repeat.circle.fill"
        case .one: "repeat.1.circle.fill"
        }
    }

    private func toggle(_ choice: Panel?) {
        withAnimation(Motion.standard) { panel = panel == choice ? nil : choice }
    }

    private func skip(by seconds: TimeInterval) {
        let target = playback.position(at: .now) + seconds
        playback.seek(to: min(max(target, 0), playback.duration))
    }

    private static let skipInterval: TimeInterval = 10
}

private struct PlaybackProgress: View {
    let playback: Playback

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.5, paused: !playback.isPositionRunning)) { context in
            let duration = playback.duration
            let position = min(max(playback.position(at: context.date), 0), duration)
            VStack(spacing: Spacing.s) {
                ProgressView(value: position, total: max(duration, 1))
                HStack {
                    Text(verbatim: Formats.trackTime(seconds: Int(position)))
                    Spacer()
                    Text(verbatim: Formats.trackTime(seconds: Int(duration)))
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RadioStage: View {
    let radio: RadioPlayer

    @Environment(\.dismiss) private var dismiss
    @FocusState private var isPlayFocused: Bool

    var body: some View {
        VStack(spacing: Spacing.xl) {
            StationArtworkImage(name: radio.station?.name, image: radio.stationImage)
                .frame(width: TVMetric.playerCover, height: TVMetric.playerCover)
                .cardArtwork()
                .elevation(.artwork)
            VStack(spacing: Spacing.xs) {
                Text(verbatim: radio.station?.name ?? "")
                    .headlineText(size: TextSize.headline)
                Text(verbatim: radio.streamTitle ?? radio.statusText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            HStack(spacing: Spacing.xl) {
                if radio.canSwitchStations {
                    Button("Previous Station", systemImage: "backward.fill") { radio.playAdjacentStation(by: -1) }
                }
                Button(radio.isPlaying ? "Pause" : "Play", systemImage: radio.isPlaying ? "pause.fill" : "play.fill") {
                    radio.togglePlayPause()
                }
                .focused($isPlayFocused)
                if radio.canSwitchStations {
                    Button("Next Station", systemImage: "forward.fill") { radio.playAdjacentStation(by: 1) }
                }
                Button("Stop", systemImage: "stop.fill") {
                    radio.stop()
                    dismiss()
                }
            }
            .playerButtons()
        }
        .frame(width: TVMetric.playerColumn)
        .defaultFocus($isPlayFocused, true)
    }
}

extension View {
    fileprivate func playerButtons() -> some View {
        labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
    }
}
#endif
