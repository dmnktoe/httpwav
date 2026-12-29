#if os(iOS)
import NowPlayingShare
import SwiftUI
import WidgetKit

public struct MixWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingShare.Kind.mix, provider: MixProvider()) { entry in
            MixWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Mix", bundle: .module))
        .description(String(localized: "The mix that fits the time of day. Tap play to start it.", bundle: .module))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct MixProvider: TimelineProvider {
    func placeholder(in context: Context) -> MostPlayedEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (MostPlayedEntry) -> Void) {
        let entry = MostPlayedEntry.current()
        completion(context.isPreview && entry.shelf.mix(at: entry.date) == nil ? .placeholder() : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MostPlayedEntry>) -> Void) {
        let current = MostPlayedEntry.current()
        let entries = current.shelf.mixDates(from: current.date).map { MostPlayedEntry(date: $0, shelf: current.shelf) }
        completion(Timeline(entries: entries, policy: entries.count > 1 ? .atEnd : .never))
    }
}

struct MixWidgetView: View {
    let entry: MostPlayedEntry

    @Environment(\.widgetFamily) private var family

    private var mix: WidgetMix? { entry.shelf.mix(at: entry.date) }

    var body: some View {
        if family == .accessoryRectangular {
            accessory
                .containerBackground(for: .widget) { Color.clear }
        } else {
            system
                .modifier(WidgetInk(tint: mix?.tint))
                .containerBackground(for: .widget) { WidgetBackground(tint: mix?.tint) }
        }
    }

    @ViewBuilder
    private var accessory: some View {
        if let mix {
            Button(intent: PlayMixIntent(playlistID: mix.id)) {
                AccessoryCard(
                    eyebrow: eyebrow, title: mix.title, detail: CollectionText.songs(mix.count), systemImage: "play.fill"
                )
            }
            .buttonStyle(.plain)
        } else {
            hint
        }
    }

    @ViewBuilder
    private var system: some View {
        if let mix {
            CollectionCard(
                eyebrow: eyebrow, title: mix.title, detail: CollectionText.songs(mix.count), covers: mix.covers,
                actionTitle: WidgetText.playTitle, actionImage: "play.fill", intent: PlayMixIntent(playlistID: mix.id)
            ) {
                Image(systemName: mix.systemImage)
                    .accessibilityHidden(true)
            }
        } else {
            hint
        }
    }

    private var hint: some View {
        CollectionHint(text: String(localized: "Mixes from your server appear here.", bundle: .module))
    }

    private var eyebrow: String {
        switch Calendar.current.component(.hour, from: entry.date) {
        case 5..<11: String(localized: "This Morning", bundle: .module)
        case 11..<17: String(localized: "This Afternoon", bundle: .module)
        case 17..<23: String(localized: "This Evening", bundle: .module)
        default: String(localized: "Tonight", bundle: .module)
        }
    }
}

#Preview("Small", as: .systemSmall) {
    MixWidget()
} timeline: {
    MostPlayedEntry.placeholder()
    MostPlayedEntry(date: .now, shelf: WidgetShelf())
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    MixWidget()
} timeline: {
    MostPlayedEntry.placeholder()
    MostPlayedEntry(date: .now, shelf: WidgetShelf())
}
#endif
