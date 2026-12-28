#if os(watchOS)
import SwiftUI
import Tokens
import WatchLink

struct KeepButton: View {
    let list: WatchTrackList

    @Environment(WatchModel.self) private var model
    @State private var isAskingToRemove = false

    var body: some View {
        let progress = model.songs.shelf.progress(of: list.collection)
        Button {
            if progress == nil {
                WatchHaptics.success()
                model.songs.keep(list)
            } else {
                WatchHaptics.click()
                isAskingToRemove = true
            }
        } label: {
            HStack(spacing: Spacing.s) {
                KeepIcon(progress: progress)
                    .frame(width: Self.icon, height: Self.icon)
                Text(progress.map { WatchCopy.kept($0, isConnected: model.isConnected) } ?? WatchCopy.keepOnWatch)
                    .font(.footnote)
                    .lineLimit(1)
                    .minimumScaleFactor(Self.textScale)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .confirmationDialog(list.title, isPresented: $isAskingToRemove) {
            Button(WatchCopy.removeFromWatch, role: .destructive) {
                model.songs.remove(list.collection)
            }
        }
    }

    private static let icon: CGFloat = 18
    private static let height: CGFloat = 32
    private static let textScale: CGFloat = 0.8
}

struct KeepIcon: View {
    let progress: WatchShelf.Progress?

    var body: some View {
        if let progress {
            if progress.isComplete {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Palette.accent)
            } else {
                ProgressRing(progress: progress.fraction, lineWidth: Self.lineWidth)
            }
        } else {
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(Palette.accent)
        }
    }

    private static let lineWidth: CGFloat = 2
}

struct KeptScreen: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let shelf = model.songs.shelf
        List {
            Section {
                if shelf.lists.isEmpty {
                    Text(WatchCopy.noSongs)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(shelf.lists, id: \.collection) { list in
                    NavigationLink(value: WatchRoute.keptCollection(list.collection, title: list.title)) {
                        row(list, progress: shelf.progress(of: list.collection))
                    }
                }
                .onDelete { offsets in
                    for collection in offsets.map({ shelf.lists[$0].collection }) {
                        model.songs.remove(collection)
                    }
                }
            } footer: {
                if shelf.bytes > 0 { Text(WatchCopy.size(shelf.bytes)) }
            }
        }
        .navigationTitle(WatchCopy.onThisWatch)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NowPlayingButton()
            }
        }
    }

    private func row(_ list: WatchTrackList, progress: WatchShelf.Progress?) -> some View {
        HStack(spacing: Spacing.s) {
            CoverImage(id: list.cover, systemImage: "music.note.list")
                .frame(width: Self.cover, height: Self.cover)
            VStack(alignment: .leading, spacing: 0) {
                Text(list.title)
                    .lineLimit(1)
                if let progress {
                    Text(WatchCopy.kept(progress, isConnected: model.isConnected))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            KeepIcon(progress: progress)
                .frame(width: Self.icon, height: Self.icon)
                .accessibilityHidden(true)
        }
    }

    private static let cover: CGFloat = 36
    private static let icon: CGFloat = 18
}
#endif
