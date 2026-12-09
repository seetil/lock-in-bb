import XCTest
@testable import LockInCore

/// Wednesday 9 December 2026.
private let wed = day("2026-12-09")
private let wedP = Period(.day, containing: wed)

/// Tasks that last more than one day, week, month or year.
final class SpanTests: XCTestCase {
    func testAThreeDayTaskShowsOnEachOfItsDays() throws {
        var p = Planner()
        let t = try p.add(title: "Move flat", in: wedP, length: 3, id: "a", today: wed)
        XCTAssertEqual(t.length, 3)
        XCTAssertEqual(t.span, 3)
        XCTAssertEqual(t.periods.map(\.start.iso), ["2026-12-09", "2026-12-10", "2026-12-11"])
        for i in 0..<3 { XCTAssertEqual(p.tasks(in: wedP.shifted(by: i)).map(\.id), ["a"]) }
        XCTAssertEqual(p.tasks(in: wedP.shifted(by: -1)), [])
        XCTAssertEqual(p.tasks(in: wedP.shifted(by: 3)), [])
        XCTAssertEqual(p.summary(of: wedP.shifted(by: 1)), Progress(done: 0, total: 1))
        XCTAssertEqual(t.whenText(today: wed), "Wed\u{00A0}9\u{00A0}Dec – Fri\u{00A0}11\u{00A0}Dec")
        XCTAssertEqual(t.daysLeft(today: wed), 3)
    }

    func testOnePeriodTasksStoreNoSpan() throws {
        var p = Planner()
        let t = try p.add(title: "Normal", in: wedP, id: "a", today: wed)
        XCTAssertNil(t.span)
        XCTAssertEqual(t.length, 1)
        XCTAssertEqual(t.whenText(today: wed), "Today")
        try p.setLength("a", 2)
        XCTAssertEqual(p.task("a")?.span, 2)
        try p.setLength("a", 1)
        XCTAssertNil(p.task("a")?.span)
    }

    func testTickedOffOnceForEveryDay() throws {
        var p = Planner()
        try p.add(title: "Move flat", in: wedP, length: 3, id: "a", today: wed)
        try p.complete("a", on: wed)
        XCTAssertEqual(p.summary(of: wedP.shifted(by: 2)), Progress(done: 1, total: 1))
    }

    func testLengthLimits() throws {
        var p = Planner()
        XCTAssertThrowsError(try p.add(title: "x", in: wedP, length: 0, today: wed))
        XCTAssertThrowsError(try p.add(title: "x", in: wedP, length: 32, today: wed))
        XCTAssertNoThrow(try p.add(title: "x", in: wedP, length: 31, id: "d", today: wed))
        XCTAssertThrowsError(try p.add(title: "y", in: Period(.year, containing: wed), length: 6, today: wed))
        XCTAssertThrowsError(try p.setLength("d", 40))
        XCTAssertEqual(p.task("d")?.length, 31)
    }

    func testLeftOverOnlyAfterTheLastDay() throws {
        var p = Planner()
        try p.add(title: "Long one", in: wedP, length: 3, id: "a", today: wed)
        XCTAssertEqual(p.leftOver(before: wedP.shifted(by: 2)), [])
        XCTAssertEqual(p.leftOver(before: wedP.shifted(by: 3)).map(\.id), ["a"])
    }

    func testOneThingCanBeOnAnyOfItsDays() throws {
        var p = Planner()
        try p.add(title: "Long one", in: wedP, length: 3, id: "a", today: wed)
        try p.add(title: "Other", in: wedP.shifted(by: 1), id: "b", today: wed)
        let thu = wed.adding(days: 1)
        XCTAssertEqual(p.oneThing(today: thu)?.id, "a")
        try p.setFocus("b", today: thu)
        XCTAssertEqual(p.oneThing(today: thu)?.id, "b")
        try p.setFocus("a", today: thu)
        XCTAssertEqual(p.oneThing(today: thu)?.id, "a")
        XCTAssertThrowsError(try p.setFocus("a", today: wed.adding(days: 3)))
    }

    /// A day task running Sunday into Monday can count towards either week's goal.
    func testCrossingIntoTheNextWeekCanLinkToEitherWeek() throws {
        var p = Planner()
        let sunday = Period(.day, containing: day("2026-12-13"))
        try p.add(title: "This week", in: Period(.week, containing: wed), id: "w1", today: wed)
        try p.add(title: "Next week", in: Period(.week, containing: wed).shifted(by: 1), id: "w2", today: wed)
        XCTAssertEqual(p.parentCandidates(for: sunday).map(\.id), ["w1"])
        XCTAssertEqual(p.parentCandidates(for: sunday, length: 2).map(\.id), ["w1", "w2"])
        try p.add(title: "Weekend trip", in: sunday, length: 2, parentId: "w2", id: "d", today: wed)
        XCTAssertEqual(p.task("d")?.parentId, "w2")
        XCTAssertNoThrow(try p.validate())
        // Shortened to just Sunday, it no longer touches next week: the link goes.
        try p.setLength("d", 1)
        XCTAssertNil(p.task("d")?.parentId)
    }

    func testATwoMonthGoalHasStepsInBothMonths() throws {
        var p = Planner()
        let dec = Period(.month, containing: wed)
        let goal = try p.add(title: "Winter fitness", in: dec, length: 2, id: "m", today: wed)
        let weeks = goal.childPeriods
        XCTAssertEqual(weeks.first?.start.iso, "2026-11-30")
        XCTAssertEqual(weeks.last?.start.iso, "2027-01-25")
        XCTAssertEqual(weeks.count, Set(weeks).count) // the week of 28 Dec – 3 Jan appears once
        XCTAssertEqual(weeks.count, 9)
        try p.add(title: "January week", in: weeks[6], parentId: "m", id: "w", today: wed)
        XCTAssertEqual(p.progress(of: "m"), Progress(done: 0, total: 1))
        // Shrinking the goal to December only unlinks the January step.
        try p.setLength("m", 1)
        XCTAssertNil(p.task("w")?.parentId)
        XCTAssertEqual(goal.whenText(today: wed), "December 2026 – January 2027")
    }

    func testMovingKeepsTheLength() throws {
        var p = Planner()
        try p.add(title: "Sprint", in: Period(.week, containing: wed), length: 2, id: "w", today: wed)
        try p.move("w", to: Period(.week, containing: wed).shifted(by: 3))
        XCTAssertEqual(p.task("w")?.length, 2)
        XCTAssertEqual(p.task("w")?.daysLeft(today: wed), 14)
    }

    func testSpanSurvivesSavingAndBadSpansAreRejected() throws {
        var p = Planner()
        try p.add(title: "Long", in: wedP, length: 4, id: "a", today: wed)
        XCTAssertEqual(try PlannerCodec.decode(try PlannerCodec.encode(p)), p)

        let one = TaskItem(id: "x", title: "x", level: .day, start: wed.iso, createdOn: wed.iso, span: 1)
        XCTAssertThrowsError(try Planner(tasks: [one]).validate())
        let tooLong = TaskItem(id: "y", title: "y", level: .year, start: "2026-01-01", createdOn: wed.iso, span: 6)
        XCTAssertThrowsError(try Planner(tasks: [tooLong]).validate())
    }
}
