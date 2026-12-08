import Foundation

/// How long a task has to get done: a day, a Monday–Sunday week, a calendar month or a calendar year.
public enum Level: String, Codable, CaseIterable, Identifiable, Comparable {
    case day, week, month, year

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        }
    }

    /// The level a parent task sits at (a day task's parent is a week task, and so on). None for a year.
    public var parent: Level? {
        switch self {
        case .day: return .week
        case .week: return .month
        case .month: return .year
        case .year: return nil
        }
    }

    /// The level of this level's child tasks. None for a day.
    public var child: Level? {
        switch self {
        case .day: return nil
        case .week: return .day
        case .month: return .week
        case .year: return .month
        }
    }

    private var rank: Int { Level.allCases.firstIndex(of: self) ?? 0 }
    public static func < (a: Level, b: Level) -> Bool { a.rank < b.rank }
}

/// One day, week, month or year on the calendar.
public struct Period: Hashable, CustomStringConvertible {
    public let level: Level
    public let start: Day
    /// Last day, included.
    public let end: Day

    /// The period of the given level that contains `day`.
    public init(_ level: Level, containing day: Day) {
        self.level = level
        switch level {
        case .day:
            start = day
            end = day
        case .week:
            start = day.weekStart
            end = day.weekStart.adding(days: 6)
        case .month:
            start = Day.first(year: day.year, month: day.month)
            end = Day.first(year: day.year, month: day.month + 1).adding(days: -1)
        case .year:
            start = Day.first(year: day.year, month: 1)
            end = Day.first(year: day.year + 1, month: 1).adding(days: -1)
        }
    }

    /// The period `n` steps later (negative = earlier).
    public func shifted(by n: Int) -> Period {
        switch level {
        case .day: return Period(.day, containing: start.adding(days: n))
        case .week: return Period(.week, containing: start.adding(days: 7 * n))
        case .month: return Period(.month, containing: Day.first(year: start.year, month: start.month + n))
        case .year: return Period(.year, containing: Day.first(year: start.year + n, month: 1))
        }
    }

    public var days: Int { end - start + 1 }

    public func contains(_ d: Day) -> Bool { d >= start && d <= end }

    /// True when the two periods share at least one day.
    public func overlaps(_ other: Period) -> Bool { start <= other.end && other.start <= end }

    /// The periods one level down that overlap this one: the days of a week, the weeks touching a month
    /// (a week that starts in the month before is included), or the months of a year. Empty for a day.
    public var children: [Period] {
        guard let child = level.child else { return [] }
        var result: [Period] = []
        var p = Period(child, containing: start)
        while p.start <= end {
            result.append(p)
            p = p.shifted(by: 1)
        }
        return result
    }

    /// "Today", "Tomorrow", "Yesterday", "Mon 7 Dec", "This week", "7 Dec – 13 Dec", "This month", "March 2027", "2027".
    public func title(today: Day) -> String {
        let current = Period(level, containing: today)
        switch level {
        case .day:
            if self == current { return "Today" }
            if self == current.shifted(by: 1) { return "Tomorrow" }
            if self == current.shifted(by: -1) { return "Yesterday" }
            return start.weekdayText
        case .week:
            if self == current { return "This week" }
            if self == current.shifted(by: 1) { return "Next week" }
            if self == current.shifted(by: -1) { return "Last week" }
            return "\(start.shortText) – \(end.shortText)"
        case .month:
            if self == current { return "This month" }
            if self == current.shifted(by: 1) { return "Next month" }
            if self == current.shifted(by: -1) { return "Last month" }
            return start.monthYearText
        case .year:
            if self == current { return "This year" }
            return String(start.year)
        }
    }

    /// The exact dates, for under a relative title: "Tue 8 Dec", "Mon 7 Dec – Sun 13 Dec", "December 2026", "2026".
    public var dateText: String {
        switch level {
        case .day: return start.weekdayText
        case .week: return "\(start.weekdayText) – \(end.weekdayText)"
        case .month: return start.monthYearText
        case .year: return String(start.year)
        }
    }

    /// A short name for choosing among siblings: "Tue 8", "w/c 7 Dec", "March", "2027".
    public var shortName: String {
        switch level {
        case .day: return start.weekdayText
        case .week: return "w/c \(start.shortText)"
        case .month: return start.monthText
        case .year: return String(start.year)
        }
    }

    public var description: String { "\(level.rawValue) \(start.iso)" }
}
