import Foundation

/// The day task picked as "the one thing" for a day.
public struct Focus: Codable, Equatable {
    /// ISO date it was picked for.
    public var day: String
    public var taskId: String

    public init(day: String, taskId: String) {
        self.day = day
        self.taskId = taskId
    }
}

/// Days in a row with at least one task ticked off.
public struct Streak: Equatable {
    /// The run ending today, or yesterday if nothing is ticked off yet today (it isn't broken until today ends).
    public let current: Int
    /// The longest run ever, including the current one.
    public let best: Int
    /// True once something has been ticked off today.
    public let todayDone: Bool

    public init(current: Int, best: Int, todayDone: Bool) {
        self.current = current
        self.best = best
        self.todayDone = todayDone
    }
}

/// How a period is going against the time that has passed.
public struct Pace: Equatable {
    public let done: Int
    public let total: Int
    /// How many should be done by the end of today if the work were spread evenly (rounded down).
    public let expected: Int
    /// Share of the period that has passed by the end of today, 0–1.
    public let elapsed: Double

    public init(done: Int, total: Int, expected: Int, elapsed: Double) {
        self.done = done
        self.total = total
        self.expected = expected
        self.elapsed = elapsed
    }

    public var behind: Int { max(0, expected - done) }
    public var isAhead: Bool { done > expected }
    public var isComplete: Bool { total > 0 && done >= total }
}

extension Period {
    /// Days left including today: the whole period if it hasn't started, 0 once it has ended.
    public func daysLeft(today: Day) -> Int {
        guard today <= end else { return 0 }
        return end - max(today, start) + 1
    }
}

extension Planner {
    /// Every day on which at least one task was ticked off.
    public func activeDays() -> Set<Day> {
        Set(tasks.compactMap { $0.completedOn.flatMap(Day.init(iso:)) })
    }

    public func streak(today: Day) -> Streak {
        let active = activeDays().filter { $0 <= today }
        let todayDone = active.contains(today)
        var current = 0
        var d = todayDone ? today : today.adding(days: -1)
        while active.contains(d) {
            current += 1
            d = d.adding(days: -1)
        }
        var best = current
        var run = 0
        var previous: Day?
        for a in active.sorted() {
            run = (previous.map { a - $0 == 1 } ?? false) ? run + 1 : 1
            best = max(best, run)
            previous = a
        }
        return Streak(current: current, best: best, todayDone: todayDone)
    }

    /// Today's "one thing": the task picked for today if it's still to do, otherwise the first one still to do.
    /// Nil when nothing is left today.
    public func oneThing(today: Day) -> TaskItem? {
        let open = tasks(in: Period(.day, containing: today)).filter { !$0.isDone }
        if let f = focus, f.day == today.iso, let picked = open.first(where: { $0.id == f.taskId }) {
            return picked
        }
        return open.first
    }

    /// Picks today's one thing (nil clears the pick). It must be one of today's tasks still to do.
    public mutating func setFocus(_ id: String?, today: Day) throws {
        guard let id = id else {
            focus = nil
            return
        }
        guard let t = task(id) else { throw PlannerError("That task has gone.") }
        guard t.covers(Period(.day, containing: today)), !t.isDone else {
            throw PlannerError("The one thing has to be one of today's tasks still to do.")
        }
        focus = Focus(day: today.iso, taskId: id)
    }

    /// Done against expected for a period, as of the end of today.
    public func pace(of period: Period, today: Day) -> Pace {
        let s = summary(of: period)
        let passed: Int
        if today < period.start { passed = 0 } else if today > period.end { passed = period.days } else { passed = today - period.start + 1 }
        let expected = s.total * passed / period.days
        return Pace(done: s.done, total: s.total, expected: expected, elapsed: Double(passed) / Double(period.days))
    }
}
