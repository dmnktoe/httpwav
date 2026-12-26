#if os(tvOS)
import AudioEngine
import DesignSystem
import NavidromeKit
import yl33lyMusicCore
import SwiftUI
import Tokens

struct QueuePanel: View {
    let session: AppModel.Session

    private var playback: Playback { session.playback }

    var body: some View {
        let upcoming = Array(playback.queue.upcoming)
        List {
            Section("Playing Next") {
                ForEach(upcoming) { entry in
                    if let track = session.content.row(for: entry.trackID) {
                        Button {
                            playback.jump(to: entry.id)
                        } label: {
                            TrackLine(track: track, number: nil, isCurrent: false, isPlaying: false, covers: session.covers)
                        }
                    }
                }
            }
        }
        .overlay {
            if upcoming.isEmpty {
                ContentUnavailableView("No Upcoming Songs", systemImage: "list.bullet")
            }
        }
    }
}

struct LyricsPanel: View {
    let session: AppModel.Session

    private var model: LyricsModel { session.lyrics }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task(id: session.playback.track?.id) { await model.load() }
    }

    @ViewBuilder
    private var content: some View {
        if let lyrics = model.lyrics {
            if lyrics.isSynced {
                SyncedLyrics(lyrics: lyrics, playback: session.playback)
            } else {
                PlainLyrics(lyrics: lyrics)
            }
        } else {
            switch model.state {
            case .notFound:
                ContentUnavailableView("No Lyrics Found", systemImage: "quote.bubble")
            case .unreachable:
                ContentUnavailableView {
                    Label("Server Unreachable", systemImage: "wifi.slash")
                } description: {
                    Text("The lyrics couldn’t be loaded.")
                } actions: {
                    Button("Try Again") {
                        Task { await model.retry() }
                    }
                }
            case .idle, .loading, .loaded:
                ProgressView()
            }
        }
    }
}

private struct SyncedLyrics: View {
    let lyrics: Lyrics
    let playback: Playback

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !playback.isPositionRunning)) { context in
            lines(current: lyrics.currentLineIndex(at: playback.position(at: context.date)))
        }
    }

    private func lines(current: Int?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                    ForEach(lyrics.lines) { line in
                        Text(verbatim: line.text)
                            .font(.headline)
                            .foregroundStyle(line.id == current ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .animation(Motion.quick, value: current)
                            .id(line.id)
                    }
                }
                .padding(.vertical, Spacing.xxl)
            }
            .scrollIndicators(.hidden)
            .onChange(of: current, initial: true) { _, index in
                guard let index else { return }
                withAnimation(Motion.standard) {
                    proxy.scrollTo(index, anchor: .center)
                }
            }
        }
    }
}

private struct PlainLyrics: View {
    let lyrics: Lyrics

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.l) {
                ForEach(lyrics.lines) { line in
                    PlainLyricsLine(text: line.text)
                        .focusable(!line.text.isEmpty)
                }
            }
            .padding(.vertical, Spacing.xxl)
        }
        .scrollIndicators(.hidden)
    }
}

private struct PlainLyricsLine: View {
    let text: String

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        Text(verbatim: text)
            .foregroundStyle(isFocused ? .primary : .secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
