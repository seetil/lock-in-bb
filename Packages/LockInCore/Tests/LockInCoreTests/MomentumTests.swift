import XCTest
@testable import LockInCore

/// Wednesday 9 December 2026.
private let wed = day("2026-12-09")

private func ticked(on days: [String]) throws -> Planner {
    var p = Planner()
    for (i, iso) in days.enumerated() {
        let d = day(iso)
        try p.add(title: "Task \(i)", in: Period(.day, containing: d), id: "t\(i)", today: d)
        try p.complete("t\(i)", on: d)
    }
    return p
}

final class StreakTests: XCTestCase {
    func testNoTasksMeansNoStreak() {
        XCTAssertEqual(Planner().streak(today: wed), Streak(current: 0, best: 0, todayDone: false))
    }

    func testCountsDaysInARowEndingToday() throws {
        let p = try ticked(on: ["2026-12-07", "2026-12-08", "2026-12-09"])
        XCTAssertEqual(p.streak(today: wed), Streak(current: 3, best: 3, todayDone: true))
    }

    func testStreakStillAliveUntilTodayEnds() throws {
        let p = try ticked(on: ["2026-12-07", "2026-12-08"])
        XCTAssertEqual(p.streak(today: wed), Streak(current: 2, best: 2, todayDone: false))
    }

    func testMissingYesterdayBreaksIt() throws {
        let p = try ticked(on: ["2026-12-06", "2026-12-07"])
        XCTAssertEqual(p.streak(today: wed), Streak(current: 0, best: 2, todayDone: false))
    }

    func testBestRemembersALongerOldRun() throws {
        let p = try ticked(on: ["2026-11-01", "2026-11-02", "2026-11-03", "2026-11-04", "2026-12-08", "2026-12-09"])
        XCTAssertEqual(p.streak(today: wed), Streak(current: 2, best: 4, todayDone: true))
    }

    func testSeveralTasksOnOneDayCountOnce() throws {
        let p = try ticked(on: ["2026-12-09", "2026-12-09", "2026-12-08"])
        XCTAssertEqual(p.streak(today: wed).current, 2)
    }

    func testAnyLevelCountsAndReopeningUndoesIt() throws {
        var p = Planner()
        try p.add(title: "Week goal", in: Period(.week, containing: wed), id: "w", today: wed)
        try p.complete("w", on: wed)
        XCTAssertEqual(p.streak(today: wed).current, 1)
        try p.reopen("w")
        XCTAssertEqual(p.streak(today: wed).current, 0)
    }

    func testDaysAfterTodayAreIgnored() throws {
        let p = try ticked(on: ["2026-12-09", "2026-12-10", "2026-12-11"])
        XCTAssertEqual(p.streak(today: wed), Streak(current: 1, best: 1, todayDone: true))
    }

    func testActiveDays() throws {
        let p = try ticked(on: ["2026-12-07", "2026-12-07", "2026-12-09"])
        XCTAssertEqual(p.activeDays(), [day("2026-12-07"), day("2026-12-09")])
    }
}

final class OneThingTests: XCTestCase {
    private func today3() throws -> Planner {
        var p = Planner()
        let d = Period(.day, containing: wed)
        try p.add(title: "First", in: d, id: "a", today: wed)
        try p.add(title: "Second", in: d, id: "b", today: wed)
        try p.add(title: "Third", in: d, id: "c", today: wed)
        try p.add(title: "Tomorrow", in: d.shifted(by: 1), id: "t", today: wed)
        return p
    }

    func testDefaultsToFirstStillToDo() throws {
        var p = try today3()
        XCTAssertEqual(p.oneThing(today: wed)?.id, "a")
        try p.complete("a", on: wed)
        XCTAssertEqual(p.oneThing(today: wed)?.id, "b")
    }

    func testNilWhenNothingLeftToday() throws {
        var p = try today3()
        for id in ["a", "b", "c"] { try p.complete(id, on: wed) }
        XCTAssertNil(p.oneThing(today: wed))
        XCTAssertNil(Planner().oneThing(today: wed))
    }

    func testPickedTaskWinsUntilItsDone() throws {
        var p = try today3()
        try p.setFocus("c", today: wed)
        XCTAssertEqual(p.oneThing(today: wed)?.id, "c")
        try p.complete("c", on: wed)
        XCTAssertEqual(p.oneThing(today: wed)?.id, "a")
    }

    func testPickOnlyCountsForItsDay() throws {
        var p = try today3()
        try p.setFocus("c", today: wed)
        // The next day, the old pick is ignored.
        let thu = wed.adding(days: 1)
        XCTAssertEqual(p.oneThing(today: thu)?.id, "t")
    }

    func testPickedTaskMovedAwayIsIgnored() throws {
        var p = try today3()
        try p.setFocus("c", today: wed)
        try p.move("c", to: Period(.day, containing: wed.adding(days: 2)))
        XCTAssertEqual(p.oneThing(today: wed)?.id, "a")
    }

    func testCanOnlyPickTodaysOpenDayTasks() throws {
        var p = try today3()
        try p.add(title: "Week", in: Period(.week, containing: wed), id: "w", today: wed)
        try p.complete("b", on: wed)
        XCTAssertThrowsError(try p.setFocus("t", today: wed))
        XCTAssertThrowsError(try p.setFocus("w", today: wed))
        XCTAssertThrowsError(try p.setFocus("b", today: wed))
        XCTAssertThrowsError(try p.setFocus("missing", today: wed))
        XCTAssertNil(p.focus)
        try p.setFocus("c", today: wed)
        try p.setFocus(nil, today: wed)
        XCTAssertNil(p.focus)
    }

    func testDeletingThePickClearsIt() throws {
        var p = try today3()
        try p.setFocus("b", today: wed)
        p.delete("a", .withSteps)
        XCTAssertEqual(p.focus, Focus(day: wed.iso, taskId: "b"))
        p.delete("b", .keepSteps)
        XCTAssertNil(p.focus)

        try p.add(title: "Week", in: Period(.week, containing: wed), id: "w", today: wed)
        try p.add(title: "Step", in: Period(.day, containing: wed), parentId: "w", id: "s", today: wed)
        try p.setFocus("s", today: wed)
        p.delete("w", .withSteps)
        XCTAssertNil(p.focus)
    }
}

final class PaceTests: XCTestCase {
    private let week = Period(.week, containing: wed)

    private func goals(_ n: Int, done: Int) throws -> Planner {
        var p = Planner()
        for i in 0..<n {
            try p.add(title: "Goal \(i)", in: week, id: "g\(i)", today: wed)
            if i < done { try p.complete("g\(i)", on: wed) }
        }
        return p
    }

    func testWednesdayIsThreeSevenths() throws {
        let pace = try goals(7, done: 1).pace(of: week, today: wed)
        XCTAssertEqual(pace.expected, 3)
        XCTAssertEqual(pace.behind, 2)
        XCTAssertEqual(pace.elapsed, 3.0 / 7.0, accuracy: 0.0001)
        XCTAssertFalse(pace.isAhead)
    }

    func testRoundsDownSoYouAreNotBehindTooSoon() throws {
        // 5 goals × 3/7 = 2.14 → 2 expected.
        let pace = try goals(5, done: 2).pace(of: week, today: wed)
        XCTAssertEqual(pace.expected, 2)
        XCTAssertEqual(pace.behind, 0)
        XCTAssertFalse(pace.isAhead)
    }

    func testAheadAndComplete() throws {
        let p = try goals(3, done: 3)
        let pace = p.pace(of: week, today: wed)
        XCTAssertTrue(pace.isAhead)
        XCTAssertTrue(pace.isComplete)
    }

    func testBeforeAndAfterThePeriod() throws {
        let p = try goals(4, done: 1)
        let before = p.pace(of: week, today: week.start.adding(days: -1))
        XCTAssertEqual(before.expected, 0)
        XCTAssertEqual(before.elapsed, 0)
        let after = p.pace(of: week, today: week.end.adding(days: 1))
        XCTAssertEqual(after.expected, 4)
        XCTAssertEqual(after.behind, 3)
        XCTAssertEqual(after.elapsed, 1)
    }

    func testEmptyPeriod() {
        let pace = Planner().pace(of: week, today: wed)
        XCTAssertEqual(pace, Pace(done: 0, total: 0, expected: 0, elapsed: 3.0 / 7.0))
        XCTAssertFalse(pace.isComplete)
    }

    func testDaysLeft() {
        XCTAssertEqual(week.daysLeft(today: wed), 5)
        XCTAssertEqual(week.daysLeft(today: week.end), 1)
        XCTAssertEqual(week.daysLeft(today: week.end.adding(days: 1)), 0)
        XCTAssertEqual(week.daysLeft(today: week.start.adding(days: -10)), 7)
        XCTAssertEqual(Period(.year, containing: wed).daysLeft(today: wed), 23)
    }
}

final class WhyTests: XCTestCase {
    func testGoalsCanHaveAWhy() throws {
        var p = Planner()
        try p.add(title: "Run a half marathon", in: Period(.year, containing: wed), id: "y", today: wed)
        try p.setWhy("y", "  To prove to myself I finish what I start.  ")
        XCTAssertEqual(p.task("y")?.why, "To prove to myself I finish what I start.")
        try p.setWhy("y", "   ")
        XCTAssertNil(p.task("y")?.why)
    }

    func testDayTasksHaveNoWhyAndLengthIsLimited() throws {
        var p = Planner()
        try p.add(title: "Run", in: Period(.day, containing: wed), id: "d", today: wed)
        try p.add(title: "Goal", in: Period(.month, containing: wed), id: "m", today: wed)
        XCTAssertThrowsError(try p.setWhy("d", "Because"))
        XCTAssertThrowsError(try p.setWhy("m", String(repeating: "x", count: Planner.maxWhyLength + 1)))
        XCTAssertNoThrow(try p.setWhy("m", String(repeating: "x", count: Planner.maxWhyLength)))
        XCTAssertThrowsError(try p.setWhy("missing", "x"))
    }

    func testValidationRejectsABadWhy() throws {
        let dayWithWhy = TaskItem(id: "d", title: "Run", level: .day, start: wed.iso, createdOn: wed.iso, why: "Because")
        XCTAssertThrowsError(try Planner(tasks: [dayWithWhy]).validate())
        let emptyWhy = TaskItem(id: "w", title: "Goal", level: .week, start: wed.weekStart.iso, createdOn: wed.iso, why: "")
        XCTAssertThrowsError(try Planner(tasks: [emptyWhy]).validate())
    }
}

/// Saving and loading the new fields, and reading files saved before they existed.
final class MomentumSavingTests: XCTestCase {
    func testWhyAndOneThingSurviveSaveAndLoad() throws {
        var p = Planner()
        try p.add(title: "Goal", in: Period(.week, containing: wed), id: "w", today: wed)
        try p.add(title: "Step", in: Period(.day, containing: wed), parentId: "w", id: "s", today: wed)
        try p.setWhy("w", "Future me will thank me")
        try p.setFocus("s", today: wed)
        let loaded = try PlannerCodec.decode(try PlannerCodec.encode(p))
        XCTAssertEqual(loaded, p)
        XCTAssertEqual(loaded.oneThing(today: wed)?.id, "s")
        XCTAssertEqual(loaded.task("w")?.why, "Future me will thank me")
    }

    func testFileFromBeforeTheseFieldsStillLoads() throws {
        let json = """
        {"tasks":[{"comment":"","createdOn":"2026-12-07","id":"a","level":"day","start":"2026-12-07","title":"Old task"}],"version":1}
        """
        let p = try PlannerCodec.decode(Data(json.utf8))
        XCTAssertNil(p.focus)
        XCTAssertNil(p.task("a")?.why)
        XCTAssertEqual(p.task("a")?.title, "Old task")
    }

    func testFileWithABadFocusIsRejected() {
        let json = """
        {"focus":{"day":"not a day","taskId":"a"},"tasks":[],"version":1}
        """
        XCTAssertThrowsError(try PlannerCodec.decode(Data(json.utf8)))
    }

    func testFocusOnAMissingTaskLoadsAndIsIgnored() throws {
        let json = """
        {"focus":{"day":"2026-12-09","taskId":"gone"},"tasks":[],"version":1}
        """
        let p = try PlannerCodec.decode(Data(json.utf8))
        XCTAssertNil(p.oneThing(today: wed))
    }
}
