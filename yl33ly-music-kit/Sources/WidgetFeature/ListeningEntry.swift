#if os(iOS)
import Foundation
import NowPlayingShare
import SwiftUI
import WidgetKit

struct ListeningEntry: TimelineEntry, Sendable {
    let date: Date
    let week: ListeningWeek?

    static func placeholder() -> ListeningEntry {
        ListeningEntry(date: Date(), week: .sample)
    }
}

extension ListeningWeek {
    static var sample: ListeningWeek {
        let today = Calendar.current.startOfDay(for: Date())
        let minutes = [48, 95, 62, 130, 24, 88, 71]
        let days = minutes.enumerated().compactMap { index, minutes in
            Calendar.current.date(byAdding: .day, value: index - (length - 1), to: today).map {
                Day(start: $0, seconds: minutes * 60)
            }
        }
        return ListeningWeek(
            account: "", days: days, previousSeconds: 27_000, topArtist: String(localized: "Artist", bundle: .module)
        )
    }
}

struct ListeningProvider: TimelineProvider {
    func placeholder(in context: Context) -> ListeningEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (ListeningEntry) -> Void) {
        let now = Date()
        let week = NowPlayingShare.readWeek()?.ending(on: now)
        completion(context.isPreview && week == nil ? .placeholder() : ListeningEntry(date: now, week: week))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ListeningEntry>) -> Void) {
        let now = Date()
        let week = NowPlayingShare.readWeek()
        let dates = week == nil ? [now] : ListeningWeek.refreshDates(from: now)
        completion(Timeline(entries: dates.map { ListeningEntry(date: $0, week: week?.ending(on: $0)) }, policy: .never))
    }
}

enum ListeningTime {
    static func spoken(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    static func clock(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .hourMinute))
    }

    static func figure(_ seconds: Int, size: CGFloat) -> AttributedString {
        let text = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
        return text.reduce(into: AttributedString()) { figure, character in
            var piece = AttributedString(String(character))
            piece.font = character.isNumber ? EditorialText.figure(size: size) : EditorialText.italic(size: size * unitShare)
            figure.append(piece)
        }
    }

    private static let unitShare: CGFloat = 0.55
}

enum EditorialText {
    static func figure(size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif).monospacedDigit()
    }

    static func italic(size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif).italic()
    }
}
#endif
