#if os(iOS)
import NowPlayingShare
import SwiftUI
import Tokens
import WidgetKit

public struct ListeningTodayWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingShare.Kind.listeningToday, provider: ListeningProvider()) { entry in
            ListeningTodayWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Listening Today", bundle: .module))
        .description(String(localized: "A ring that closes once you listened as long as on a usual day.", bundle: .module))
        .supportedFamilies([.accessoryCircular])
    }
}

struct ListeningTodayWidgetView: View {
    let entry: ListeningEntry

    private var share: Double { entry.week?.todayShare ?? 0 }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                AccessoryWidgetBackground()
                    .clipShape(.circle)
                ring
                center
                    .padding(side * Self.centerInset)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(.smooth, value: share)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Listening Today", bundle: .module))
        .accessibilityValue(Text(verbatim: ListeningTime.spoken(entry.week?.today ?? 0)))
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(WidgetLink.statistics.url)
    }

    private var ring: some View {
        let end = min(share, 1)
        return ZStack {
            Circle()
                .stroke(.white.opacity(Self.trackOpacity), lineWidth: Self.line)
            if end > 0 {
                Circle()
                    .trim(from: 0, to: end)
                    .stroke(.white, style: StrokeStyle(lineWidth: Self.line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(Self.line / 2)
        .widgetAccentable()
    }

    @ViewBuilder
    private var center: some View {
        if let week = entry.week {
            VStack(spacing: -Spacing.xxs) {
                Text(verbatim: ListeningTime.clock(week.today))
                    .font(EditorialText.figure(size: Self.figureSize).weight(.semibold))
                    .tracking(Self.figureTracking)
                    .contentTransition(.numericText())
                Text("today", bundle: .module)
                    .font(.system(size: Self.labelSize, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(Self.textScale)
        } else {
            LogoMark(height: Self.markHeight)
        }
    }

    private static let line: CGFloat = 5
    private static let centerInset: CGFloat = 0.16
    private static let trackOpacity = 0.25
    private static let figureSize: CGFloat = 19
    private static let figureTracking: CGFloat = -0.5
    private static let labelSize: CGFloat = 10
    private static let textScale: CGFloat = 0.6
    private static let markHeight: CGFloat = 20
}

#Preview("Listening Today", as: .accessoryCircular) {
    ListeningTodayWidget()
} timeline: {
    ListeningEntry.placeholder()
    ListeningEntry(date: .now, week: ListeningWeek(account: "", days: []).ending(on: .now))
    ListeningEntry(date: .now, week: nil)
}
#endif
