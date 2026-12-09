import Foundation

/// A task can last more than one period: a 3-day task, a 2-week goal, a 3-month goal.
/// It shows in every period it covers and is ticked off once.
extension TaskItem {
    /// How many days, weeks, months or years it lasts (1 unless it spans more).
    public var length: Int { max(1, span ?? 1) }

    /// Its first period.
    public var firstPeriod: Period? { period }

    /// Its last period (the same as the first for a one-period task).
    public var lastPeriod: Period? { period?.shifted(by: length - 1) }

    /// Every period it covers, in order.
    public var periods: [Period] {
        guard let first = period else { return [] }
        return (0..<length).map { first.shifted(by: $0) }
    }

    /// True when the task is in this period (same level, and the period is one of the ones it covers).
    public func covers(_ p: Period) -> Bool {
        guard p.level == level, let first = period, let last = lastPeriod else { return false }
        return p.start >= first.start && p.start <= last.start
    }

    /// True when any day of the task falls in the period (any level).
    public func touches(_ p: Period) -> Bool { touches(from: p.start, to: p.end) }

    /// True when the two tasks share at least one day.
    public func touches(_ other: TaskItem) -> Bool {
        guard let a = other.period, let b = other.lastPeriod else { return false }
        return touches(from: a.start, to: b.end)
    }

    /// True when any day of the task falls between these two days (included).
    public func touches(from: Day, to: Day) -> Bool {
        guard let first = period, let last = lastPeriod else { return false }
        return first.start <= to && from <= last.end
    }

    /// The periods one level down across the whole task, without repeats
    /// (a two-month goal's weeks: the week spanning the two months appears once).
    public var childPeriods: [Period] {
        var seen = Set<Period>()
        var result: [Period] = []
        for p in periods {
            for c in p.children where !seen.contains(c) {
                seen.insert(c)
                result.append(c)
            }
        }
        return result
    }

    /// Days left including today, to the end of its last period.
    public func daysLeft(today: Day) -> Int {
        guard let first = period, let last = lastPeriod, today <= last.end else { return 0 }
        return last.end - max(today, first.start) + 1
    }

    /// "Today", "Mon 7 Dec – Wed 9 Dec", "7 Dec – 27 Dec", "December 2026 – February 2027", "2026 – 2028".
    public func whenText(today: Day) -> String {
        guard let first = period else { return level.title }
        guard length > 1, let last = lastPeriod else { return first.title(today: today) }
        switch level {
        case .day: return "\(first.start.weekdayText) – \(last.start.weekdayText)"
        case .week: return "\(first.start.shortText) – \(last.end.shortText)"
        case .month: return "\(first.start.monthYearText) – \(last.start.monthYearText)"
        case .year: return "\(first.start.year) – \(last.start.year)"
        }
    }
}

extension Level {
    /// The most periods a task at this level can last.
    public var maxLength: Int {
        switch self {
        case .day: return 31
        case .week: return 12
        case .month: return 12
        case .year: return 5
        }
    }
}
