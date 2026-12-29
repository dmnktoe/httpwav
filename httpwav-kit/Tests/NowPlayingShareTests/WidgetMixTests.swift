import Foundation
import Testing
import NowPlayingShare

@Suite("Widget mixes")
struct WidgetMixTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private let shelf = WidgetShelf(mixes: [5, 11, 17, 23].map {
        WidgetMix(startHour: $0, id: "\($0)", title: "", systemImage: "moon", count: 1, tint: .brand)
    })

    private func date(hour: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 7, hour: hour, minute: 30)))
    }

    @Test("The mix changes with the time of day and lasts past midnight", arguments: [
        (4, "23"), (5, "5"), (10, "5"), (11, "11"), (18, "17"), (23, "23"), (0, "23"),
    ])
    func mix(hour: Int, id: String) throws {
        #expect(shelf.mix(at: try date(hour: hour), calendar: calendar)?.id == id)
    }

    @Test("The timeline runs through every change until the end of tomorrow")
    func dates() throws {
        let now = try date(hour: 12)
        let dates = shelf.mixDates(from: now, calendar: calendar)
        #expect(dates.first == now)
        #expect(dates.map { calendar.component(.hour, from: $0) } == [12, 17, 23, 5, 11, 17, 23])
        #expect(dates == dates.sorted())
    }

    @Test("Without mixes there is one entry and nothing to show")
    func empty() throws {
        let now = try date(hour: 12)
        #expect(WidgetShelf().mix(at: now) == nil)
        #expect(WidgetShelf().mixDates(from: now) == [now])
    }

    @Test("A shelf stored by an earlier version still decodes")
    func earlierVersion() throws {
        let stored = Data(#"{"recentlyPlayed":[],"mostPlayed":[]}"#.utf8)
        #expect(try JSONDecoder().decode(WidgetShelf.self, from: stored) == WidgetShelf())
    }
}
