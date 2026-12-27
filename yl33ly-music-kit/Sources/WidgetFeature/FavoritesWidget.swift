#if os(iOS)
import NowPlayingShare
import SwiftUI
import Tokens
import WidgetKit

public struct FavoritesWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingShare.Kind.favorites, provider: MostPlayedProvider()) { entry in
            FavoritesWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Favorites", bundle: .module))
        .description(String(localized: "Your favorite songs, shuffled with one tap.", bundle: .module))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct FavoritesWidgetView: View {
    let entry: MostPlayedEntry

    @Environment(\.widgetFamily) private var family

    private var favorites: WidgetFavorites? {
        entry.shelf.favorites.flatMap { $0.count > 0 ? $0 : nil }
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Button(intent: ShuffleFavoritesIntent()) { circular }
                .buttonStyle(.plain)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            rectangular
                .containerBackground(for: .widget) { Color.clear }
        default:
            system
                .modifier(WidgetInk(tint: nil))
                .containerBackground(for: .widget) { WidgetBackground(tint: nil) }
        }
    }

    private var circular: some View {
        ZStack {
            Circle()
                .strokeBorder(.white.opacity(Self.lineOpacity), lineWidth: Stroke.hairline)
            VStack(spacing: 0) {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .widgetAccentable()
                Text(favorites?.count ?? 0, format: .number.notation(.compactName))
                    .font(EditorialText.figure(size: Self.countSize))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.countScale)
            }
            .padding(Spacing.s)
        }
        .contentShape(.circle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(shuffleTitle), \(title)"))
    }

    @ViewBuilder
    private var rectangular: some View {
        if let favorites {
            Button(intent: ShuffleFavoritesIntent()) {
                AccessoryCard(
                    eyebrow: title, title: CollectionText.songs(favorites.count),
                    detail: favorites.latest ?? shuffleTitle, systemImage: "heart.fill"
                )
            }
            .buttonStyle(.plain)
        } else {
            hint
        }
    }

    @ViewBuilder
    private var system: some View {
        if let favorites {
            CollectionCard(
                eyebrow: title, title: CollectionText.songs(favorites.count), detail: favorites.latest ?? "",
                covers: favorites.covers, actionTitle: shuffleTitle, actionImage: "shuffle", intent: ShuffleFavoritesIntent()
            ) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Palette.favorite)
                    .accessibilityHidden(true)
            }
        } else {
            hint
        }
    }

    private var hint: some View {
        CollectionHint(text: String(localized: "Songs you mark with the heart appear here.", bundle: .module))
    }

    private var title: String { String(localized: "Favorites", bundle: .module) }
    private var shuffleTitle: String { String(localized: "Shuffle", bundle: .module) }

    private static let countSize: CGFloat = 22
    private static let countScale: CGFloat = 0.6
    private static let lineOpacity = 0.6
}

#Preview("Small", as: .systemSmall) {
    FavoritesWidget()
} timeline: {
    MostPlayedEntry.placeholder()
    MostPlayedEntry(date: .now, shelf: WidgetShelf())
}

#Preview("Circular", as: .accessoryCircular) {
    FavoritesWidget()
} timeline: {
    MostPlayedEntry.placeholder()
}
#endif
