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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetText.secondary)
                Spacer(minLength: 0)
                badge
                    .font(.footnote.weight(.semibold))
                    .widgetAccentable()
            }
            .lineLimit(1)
            Text(title)
                .font(.title3.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(Self.titleScale)
                .padding(.top, Spacing.xxs)
            Text(detail)
                .font(.caption)
                .foregroundStyle(WidgetText.secondary)
                .lineLimit(1)
            Spacer(minLength: Spacing.xs)
            HStack(spacing: Spacing.s) {
                Button(intent: intent) {
                    WidgetCapsuleLabel(title: actionTitle, systemImage: actionImage)
                        .frame(height: Self.controlHeight)
                }
                .buttonStyle(.plain)
                if family == .systemMedium {
                    Spacer(minLength: 0)
                    LogoMark(height: Self.markHeight)
                        .foregroundStyle(WidgetText.secondary)
                        .widgetAccentable()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static var titleScale: CGFloat { 0.8 }
    private static var controlHeight: CGFloat { 28 }
    private static var markHeight: CGFloat { 14 }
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
    var showsMark = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Spacing.xs) {
                if showsMark { LogoMark(height: Self.markHeight) }
                Text(eyebrow)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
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

    private static let titleScale: CGFloat = 0.8
    private static let markHeight: CGFloat = 11
}

struct CollectionHint: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote)
            .minimumScaleFactor(Self.scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private static let scale: CGFloat = 0.7
}

enum CollectionText {
    static func songs(_ count: Int) -> String {
        String(localized: "\(count) songs", bundle: .module)
    }
}
#endif
