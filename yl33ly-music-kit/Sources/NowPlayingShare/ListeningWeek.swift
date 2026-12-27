import Foundation

public struct ListeningWeek: Codable, Sendable, Equatable {
    public struct Day: Codable, Sendable, Equatable, Identifiable {
        public var start: Date
        public var seconds: Int

        public var id: Date { start }

        public init(start: Date, seconds: Int) {
            self.start = start
            self.seconds = seconds
        }
    }

    public var account: String
    public var days: [Day]
    public var previousSeconds: Int?
    public var topArtist: String?

    public init(account: String, days: [Day], previousSeconds: Int? = nil, topArtist: String? = nil) {
        self.account = account
        self.days = days
        self.previousSeconds = previousSeconds
        self.topArtist = topArtist
    }

    public static let length = 7

    public var seconds: Int { days.reduce(0) { $0 + $1.seconds } }
    public var today: Int { days.last?.seconds ?? 0 }
    public var longestDay: Int { days.map(\.seconds).max() ?? 0 }

    public var usualDay: Int {
        guard days.count > 1 else { return 0 }
        return days.dropLast().reduce(0) { $0 + $1.seconds } / (days.count - 1)
    }

    public var todayShare: Double {
        guard today > 0 else { return 0 }
        return usualDay > 0 ? Double(today) / Double(usualDay) : 1
    }

    public var change: Double? {
        guard let previousSeconds, previousSeconds > 0 else { return nil }
        return Double(seconds - previousSeconds) / Double(previousSeconds)
    }

    public func ending(on date: Date, calendar: Calendar = .current) -> ListeningWeek {
        let today = calendar.startOfDay(for: date)
        let window = (0..<Self.length).reversed().compactMap { offset -> Day? in
            guard let start = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let known = days.filter { calendar.isDate($0.start, inSameDayAs: start) }
            return Day(start: start, seconds: known.reduce(0) { $0 + $1.seconds })
        }
        var week = self
        week.days = window
        if let last = days.last, !calendar.isDate(last.start, inSameDayAs: today) {
            week.previousSeconds = nil
            week.topArtist = nil
        }
        return week
    }

    public static func refreshDates(from date: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: date)
        return [date] + (1...length).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }
}
