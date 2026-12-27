#if os(iOS)
import NowPlayingShare
import SwiftUI
import Tokens
import WidgetKit

public struct ListeningWeekWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingShare.Kind.listeningWeek, provider: ListeningProvider()) { entry in
            ListeningWeekWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Listening Week", bundle: .module))
        .description(String(localized: "How long you listened in the last seven days, day by day.", bundle: .module))
        .supportedFamilies([.accessoryRectangular])
    }
}

struct ListeningWeekWidgetView: View {
    let entry: ListeningEntry

    var body: some View {
        Group {
            if let week = entry.week {
                card(week)
            } else {
                empty
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(WidgetLink.statistics.url)
    }

    private var empty: some View {
        Text("Open yl33ly Music to see your listening time.", bundle: .module)
            .font(EditorialText.italic(size: Self.emptySize))
            .lineLimit(3)
    }

    private func card(_ week: ListeningWeek) -> some View {
        HStack(alignment: .bottom, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Last seven days", bundle: .module)
                    .font(EditorialText.italic(size: Self.labelSize))
                    .foregroundStyle(.secondary)
                Text(ListeningTime.figure(week.seconds, size: Self.figureSize))
                    .tracking(Self.figureTracking)
                    .minimumScaleFactor(Self.figureScale)
                    .contentTransition(.numericText())
                    .widgetAccentable()
                Spacer(minLength: 0)
                detail(week)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            bars(week)
                .frame(width: Self.chartWidth)
                .padding(.top, Spacing.s)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Listening Week", bundle: .module))
        .accessibilityValue(Text(verbatim: spoken(week)))
    }

    private func detail(_ week: ListeningWeek) -> some View {
        HStack(spacing: Spacing.xs) {
            if let change = week.change {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: change < 0 ? "arrow.down.right" : "arrow.up.right")
                        .imageScale(.small)
                    Text(abs(change), format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                }
                .fixedSize()
            }
            if let artist = week.topArtist {
                Text(artist)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption2)
    }

    private func spoken(_ week: ListeningWeek) -> String {
        var parts = [ListeningTime.spoken(week.seconds)]
        if let change = week.change {
            parts.append(change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))
        }
        if let artist = week.topArtist { parts.append(artist) }
        return parts.joined(separator: ", ")
    }

    // MARK: - Days

    private func bars(_ week: ListeningWeek) -> some View {
        VStack(spacing: Spacing.xs) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(week.days) { day in
                    let isToday = day.id == week.days.last?.id
                    GeometryReader { proxy in
                        Capsule()
                            .fill(.white.opacity(isToday ? 1 : Self.pastOpacity))
                            .frame(width: Self.barWidth, height: height(of: day, in: week, available: proxy.size.height))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                    .widgetAccentable(isToday)
                }
            }
            Rectangle()
                .fill(.white.opacity(Self.lineOpacity))
                .frame(height: Stroke.hairline)
        }
        .animation(.smooth, value: week.days)
    }

    private func height(of day: ListeningWeek.Day, in week: ListeningWeek, available: CGFloat) -> CGFloat {
        guard week.longestDay > 0 else { return Self.barWidth }
        return max(Self.barWidth, available * CGFloat(day.seconds) / CGFloat(week.longestDay))
    }

    private static let labelSize: CGFloat = 13
    private static let emptySize: CGFloat = 15
    private static let figureSize: CGFloat = 32
    private static let figureTracking: CGFloat = -0.8
    private static let figureScale: CGFloat = 0.6
    private static let chartWidth: CGFloat = 50
    private static let barWidth: CGFloat = 2.5
    private static let pastOpacity = 0.5
    private static let lineOpacity = 0.4
}

#Preview("Listening Week", as: .accessoryRectangular) {
    ListeningWeekWidget()
} timeline: {
    ListeningEntry.placeholder()
    ListeningEntry(date: .now, week: ListeningWeek(account: "", days: []).ending(on: .now))
    ListeningEntry(date: .now, week: nil)
}
#endif
