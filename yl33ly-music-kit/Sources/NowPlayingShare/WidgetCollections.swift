import Foundation

public struct WidgetFavorites: Codable, Sendable, Equatable {
    public var count: Int
    public var latest: String?
    public var covers: [String]

    public init(count: Int, latest: String? = nil, covers: [String] = []) {
        self.count = count
        self.latest = latest
        self.covers = covers
    }
}

public struct WidgetMix: Codable, Sendable, Equatable {
    public var startHour: Int
    public var id: String
    public var title: String
    public var systemImage: String
    public var count: Int
    public var tint: WidgetTint
    public var covers: [String]

    public init(
        startHour: Int, id: String, title: String, systemImage: String, count: Int, tint: WidgetTint, covers: [String] = []
    ) {
        self.startHour = startHour
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.count = count
        self.tint = tint
        self.covers = covers
    }
}

extension WidgetShelf {
    public static let coverWall = 4

    public func mix(at date: Date, calendar: Calendar = .current) -> WidgetMix? {
        let hour = calendar.component(.hour, from: date)
        let sorted = (mixes ?? []).sorted { $0.startHour < $1.startHour }
        return sorted.last { $0.startHour <= hour } ?? sorted.last
    }

    public func mixDates(from date: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: date)
        let starts = (0...1).flatMap { offset -> [Date] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return [] }
            return (mixes ?? []).compactMap { calendar.date(bySettingHour: $0.startHour, minute: 0, second: 0, of: day) }
        }
        return [date] + starts.filter { $0 > date }.sorted()
    }
}
