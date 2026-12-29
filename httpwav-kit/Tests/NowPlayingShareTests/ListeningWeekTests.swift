import Foundation
import Testing
import NowPlayingShare

@Suite("Listening week")
struct ListeningWeekTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
        return calendar
    }()

    private func date(_ day: Int, month: Int = 6, hour: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)))
    }

    private func week(_ seconds: [Int], from day: Int, month: Int = 6) throws -> ListeningWeek {
        let days = try seconds.enumerated().map {
            ListeningWeek.Day(start: try date(day + $0.offset, month: month), seconds: $0.element)
        }
        return ListeningWeek(account: "a", days: days, previousSeconds: 1000, topArtist: "Artist")
    }

    @Test("Today is compared with the average of the six days before")
    func comparesToday() throws {
        let week = try week([600, 0, 600, 0, 600, 0, 150], from: 1)
        #expect(week.seconds == 1950)
        #expect(week.usualDay == 300)
        #expect(week.todayShare == 0.5)
        #expect(week.change == 0.95)
    }

    @Test("A first day of listening fills the ring, a silent one leaves it empty")
    func withoutHistory() throws {
        #expect(try week([0, 0, 0, 0, 0, 0, 60], from: 1).todayShare == 1)
        #expect(try week([60, 0, 0, 0, 0, 0, 0], from: 1).todayShare == 0)
        #expect(ListeningWeek(account: "a", days: [], previousSeconds: 0).change == nil)
    }

    @Test("On the same day nothing moves")
    func sameDay() throws {
        let week = try week([1, 2, 3, 4, 5, 6, 7], from: 1)
        #expect(week.ending(on: try date(7, hour: 23), calendar: calendar) == week)
    }

    @Test("After midnight the oldest day drops out and today starts empty")
    func rollsOver() throws {
        let moved = try week([1, 2, 3, 4, 5, 6, 7], from: 1).ending(on: try date(9, hour: 1), calendar: calendar)
        #expect(moved.days.map(\.seconds) == [3, 4, 5, 6, 7, 0, 0])
        #expect(moved.previousSeconds == nil)
        #expect(moved.topArtist == nil)
    }

    @Test("A week without plays still has seven days")
    func emptyWeek() throws {
        let week = ListeningWeek(account: "a", days: []).ending(on: try date(9), calendar: calendar)
        #expect(week.days.count == ListeningWeek.length)
        #expect(week.longestDay == 0)
    }

    @Test("The clock change keeps every day in place")
    func clockChange() throws {
        let week = try week([1, 2, 3, 4, 5, 6, 7], from: 24, month: 3)
        let moved = week.ending(on: try date(31, month: 3, hour: 12), calendar: calendar)
        #expect(moved.days.map(\.seconds) == [2, 3, 4, 5, 6, 7, 0])
    }

    @Test("The widget refreshes now and at each of the next midnights")
    func refreshDates() throws {
        let now = try date(7, hour: 15)
        let dates = ListeningWeek.refreshDates(from: now, calendar: calendar)
        #expect(dates.count == ListeningWeek.length + 1)
        #expect(dates.first == now)
        #expect(dates.dropFirst().first == (try date(8)))
    }
}
