#if os(iOS)
import AppIntents
import NowPlayingShare
import SwiftUI
import Tokens
import WidgetKit

struct CollectionCard<PlayIntent: AppIntent, Badge: View>: View {
    let eyebrow: String
    let title: String
    let detail: String
    let covers: [String]
    let actionTitle: String
    let actionImage: String
    let intent: PlayIntent
    @ViewBuilder let badge: Badge

    @Environment(\.widgetFamily) private var family

    var body: some View {
        HStack(spacing: Spacing.l) {
            texts
            if family == .systemMedium, !covers.isEmpty {
                CoverWall(covers: covers)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(eyebrow)
                    .font(EditorialText.italic(size: Self.eyebrowSize))
                    .foregroundStyle(WidgetText.secondary)
                Spacer(minLength: 0)
                badge
                    .font(.footnote.weight(.semibold))
                    .widgetAccentable()
            }
            .lineLimit(1)
            Text(title)
                .font(EditorialText.figure(size: Self.titleSize))
                .tracking(Self.titleTracking)
                .lineLimit(2)
                .minimumScaleFactor(Self.titleScale)
                .padding(.top, Spacing.xxs)
            Text(detail)
                .font(.caption)
                .foregroundStyle(WidgetText.secondary)
                .lineLimit(1)
            Spacer(minLength: Spacing.xs)
            Button(intent: intent) {
                WidgetCapsuleLabel(title: actionTitle, systemImage: actionImage)
                    .frame(height: Self.controlHeight)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static var eyebrowSize: CGFloat { 14 }
    private static var titleSize: CGFloat { 28 }
    private static var titleTracking: CGFloat { -0.6 }
    private static var titleScale: CGFloat { 0.6 }
    private static var controlHeight: CGFloat { 28 }
}

struct CoverWall: View {
    let covers: [String]

    var body: some View {
        Group {
            if covers.count < WidgetShelf.coverWall {
                WidgetCover(key: covers.first, cornerRadius: Radius.tile)
            } else {
                Grid(horizontalSpacing: Spacing.xs, verticalSpacing: Spacing.xs) {
                    ForEach(0..<Self.side, id: \.self) { row in
                        GridRow {
                            ForEach(0..<Self.side, id: \.self) { column in
                                WidgetCover(key: covers[row * Self.side + column], cornerRadius: Radius.thumbnail)
                            }
                        }
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private static let side = 2
}

struct AccessoryCard: View {
    let eyebrow: String
    let title: String
    let detail: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(eyebrow)
                .font(EditorialText.italic(size: Self.eyebrowSize))
                .foregroundStyle(.secondary)
            Text(title)
                .font(EditorialText.figure(size: Self.titleSize))
                .tracking(Self.titleTracking)
                .minimumScaleFactor(Self.titleScale)
                .widgetAccentable()
            Spacer(minLength: 0)
            Label(detail, systemImage: systemImage)
                .labelIconToTitleSpacing(Spacing.xs)
                .font(.caption2)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private static let eyebrowSize: CGFloat = 13
    private static let titleSize: CGFloat = 28
    private static let titleTracking: CGFloat = -0.6
    private static let titleScale: CGFloat = 0.6
}

struct CollectionHint: View {
    let text: String

    var body: some View {
        Text(text)
            .font(EditorialText.italic(size: Self.size))
            .minimumScaleFactor(Self.scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private static let size: CGFloat = 15
    private static let scale: CGFloat = 0.7
}

enum CollectionText {
    static func songs(_ count: Int) -> String {
        String(localized: "\(count) songs", bundle: .module)
    }
}
#endif
