#if os(iOS)
import NowPlayingShare
import SwiftUI
import Tokens
import WidgetKit

public struct ContinueListeningWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingShare.Kind.continueListening, provider: MostPlayedProvider()) { entry in
            ContinueListeningWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Continue Listening", bundle: .module))
        .description(String(localized: "Pick up the albums you played last where you stopped.", bundle: .module))
        .supportedFamilies([.systemMedium, .accessoryRectangular])
    }
}

struct ContinueListeningWidgetView: View {
    let entry: MostPlayedEntry

    @Environment(\.widgetFamily) private var family

    private var albums: [WidgetItem] { entry.shelf.recentlyPlayed }
    private var title: String { String(localized: "Continue Listening", bundle: .module) }

    var body: some View {
        if family == .accessoryRectangular {
            accessory
                .containerBackground(for: .widget) { Color.clear }
        } else {
            shelf
                .modifier(WidgetInk(tint: nil))
                .containerBackground(for: .widget) { WidgetBackground(tint: nil) }
        }
    }

    @ViewBuilder
    private var accessory: some View {
        if let album = albums.first {
            Button(intent: ContinueListeningIntent(albumID: album.id)) {
                HStack(spacing: Spacing.s) {
                    AccessoryCard(
                        eyebrow: title, title: album.title, detail: album.subtitle, systemImage: "play.fill", showsMark: false
                    )
                    WidgetCover(key: album.cover, cornerRadius: Radius.thumbnail)
                        .frame(width: Self.accessoryCover)
                }
            }
            .buttonStyle(.plain)
        } else {
            hint
        }
    }

    @ViewBuilder
    private var shelf: some View {
        if albums.isEmpty {
            hint
        } else {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.headline)
                        .lineLimit(1)
                        .widgetAccentable()
                    Spacer(minLength: Spacing.s)
                    LogoMark(height: Self.markHeight)
                        .foregroundStyle(WidgetText.secondary)
                        .widgetAccentable()
                }
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: Spacing.m) {
                    ForEach(albums) { album in
                        Button(intent: ContinueListeningIntent(albumID: album.id)) { tile(album) }
                            .buttonStyle(.plain)
                    }
                    ForEach(albums.count..<max(albums.count, WidgetShelf.recentlyPlayedLimit), id: \.self) { _ in
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func tile(_ album: WidgetItem) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            WidgetCover(key: album.cover, cornerRadius: Radius.thumbnail)
            Text(album.title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(WidgetText.playTitle), \(album.title), \(album.subtitle)"))
    }

    private var hint: some View {
        CollectionHint(text: String(localized: "Albums you play appear here.", bundle: .module))
    }

    private static let markHeight: CGFloat = 14
    private static let accessoryCover: CGFloat = 44
}

#Preview("Medium", as: .systemMedium) {
    ContinueListeningWidget()
} timeline: {
    MostPlayedEntry.placeholder()
    MostPlayedEntry(date: .now, shelf: WidgetShelf())
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    ContinueListeningWidget()
} timeline: {
    MostPlayedEntry.placeholder()
}
#endif
