import XCTest
@testable import LockInCore

private let today = day("2026-12-08")
private let thisDay = Period(.day, containing: today)
private let thisWeek = Period(.week, containing: today)
private let thisMonth = Period(.month, containing: today)
private let thisYear = Period(.year, containing: today)

final class AddingTests: XCTestCase {
    func testAddStoresThePeriodStart() throws {
        var p = Planner()
        let t = try p.add(title: "  Gym  ", in: thisWeek, id: "a", today: today)
        XCTAssertEqual(t.title, "Gym")
        XCTAssertEqual(t.level, .week)
        XCTAssertEqual(t.start, "2026-12-07")
        XCTAssertEqual(t.createdOn, "2026-12-08")
        XCTAssertFalse(t.isDone)
        XCTAssertEqual(t.period, thisWeek)
        XCTAssertEqual(p.tasks, [t])
    }

    func testRejectsEmptyLongOrControlCharacterTitles() {
        var p = Planner()
        XCTAssertThrowsError(try p.add(title: "   ", in: thisDay, today: today))
        XCTAssertThrowsError(try p.add(title: String(repeating: "x", count: 201), in: thisDay, today: today))
        XCTAssertThrowsError(try p.add(title: "a\u{0007}b", in: thisDay, today: today))
        XCTAssertNoThrow(try p.add(title: String(repeating: "x", count: 200), in: thisDay, today: today))
        XCTAssertEqual(p.tasks.count, 1)
    }

    func testRejectsDuplicateIds() throws {
        var p = Planner()
        try p.add(title: "One", in: thisDay, id: "a", today: today)
        XCTAssertThrowsError(try p.add(title: "Two", in: thisDay, id: "a", today: today))
    }

    func testParentMustBeOneLevelUp() throws {
        var p = Planner()
        try p.add(title: "Year goal", in: thisYear, id: "y", today: today)
        try p.add(title: "Month goal", in: thisMonth, id: "m", today: today)
        XCTAssertThrowsError(try p.add(title: "Day", in: thisDay, parentId: "m", today: today)) // skips the week
        XCTAssertThrowsError(try p.add(title: "Week", in: thisWeek, parentId: "y", today: today))
        XCTAssertNoThrow(try p.add(title: "Week", in: thisWeek, parentId: "m", today: today))
        XCTAssertThrowsError(try p.add(title: "Year", in: thisYear, parentId: "y", today: today))
    }

    func testParentMustOverlap() throws {
        var p = Planner()
        try p.add(title: "December", in: thisMonth, id: "dec", today: today)
        // The week of 28 Dec – 3 Jan touches December, so it can count towards it.
        XCTAssertNoThrow(try p.add(title: "Over new year", in: Period(.week, containing: day("2027-01-02")), parentId: "dec", today: today))
        XCTAssertThrowsError(try p.add(title: "Mid Jan", in: Period(.week, containing: day("2027-01-14")), parentId: "dec", today: today))
    }

    func testMissingParent() {
        var p = Planner()
        XCTAssertThrowsError(try p.add(title: "Orphan", in: thisDay, parentId: "nope", today: today)) {
            XCTAssertEqual(($0 as? PlannerError)?.message, "The task you chose to link to has gone.")
        }
    }
}

final class ReadingTests: XCTestCase {
    func testTasksInAPeriodPutDoneLast() throws {
        var p = Planner()
        try p.add(title: "A", in: thisDay, id: "a", today: today)
        try p.add(title: "B", in: thisDay, id: "b", today: today)
        try p.add(title: "C", in: thisDay, id: "c", today: today)
        try p.add(title: "Tomorrow", in: thisDay.shifted(by: 1), id: "t", today: today)
        try p.add(title: "Week", in: thisWeek, id: "w", today: today)
        try p.complete("a", on: today)
        XCTAssertEqual(p.tasks(in: thisDay).map(\.id), ["b", "c", "a"])
        XCTAssertEqual(p.tasks(in: thisWeek).map(\.id), ["w"])
        XCTAssertEqual(p.summary(of: thisDay), Progress(done: 1, total: 3))
    }

    func testParentCandidatesAreOneLevelUpAndOverlapping() throws {
        var p = Planner()
        try p.add(title: "This week", in: thisWeek, id: "w1", today: today)
        try p.add(title: "Next week", in: thisWeek.shifted(by: 1), id: "w2", today: today)
        try p.add(title: "Month", in: thisMonth, id: "m", today: today)
        XCTAssertEqual(p.parentCandidates(for: thisDay).map(\.id), ["w1"])
        XCTAssertEqual(p.parentCandidates(for: thisWeek).map(\.id), ["m"])
        XCTAssertEqual(p.parentCandidates(for: thisYear).map(\.id), [])
    }

    func testLeftOverIsUnfinishedFromEarlierPeriods() throws {
        var p = Planner()
        try p.add(title: "Old done", in: thisDay.shifted(by: -2), id: "a", today: today)
        try p.add(title: "Old open", in: thisDay.shifted(by: -2), id: "b", today: today)
        try p.add(title: "Older open", in: thisDay.shifted(by: -5), id: "c", today: today)
        try p.add(title: "Today", in: thisDay, id: "d", today: today)
        try p.add(title: "Last week", in: thisWeek.shifted(by: -1), id: "w", today: today)
        try p.complete("a", on: today)
        XCTAssertEqual(p.leftOver(before: thisDay).map(\.id), ["c", "b"])
        XCTAssertEqual(p.leftOver(before: thisWeek).map(\.id), ["w"])
        XCTAssertEqual(p.leftOver(before: thisDay.shifted(by: -5)).map(\.id), [])
    }
}

final class ProgressTests: XCTestCase {
    /// Year goal → 2 months → (month 1 has 3 weeks) → (week 1 has 2 days).
    private func tree() throws -> Planner {
        var p = Planner()
        try p.add(title: "Run a half marathon", in: thisYear, id: "y", today: today)
        try p.add(title: "Build to 10k", in: thisMonth, parentId: "y", id: "m1", today: today)
        try p.add(title: "Build to 15k", in: thisMonth.shifted(by: -1), parentId: "y", id: "m2", today: today)
        try p.add(title: "3 runs", in: thisWeek, parentId: "m1", id: "w1", today: today)
        try p.add(title: "4 runs", in: thisWeek.shifted(by: 1), parentId: "m1", id: "w2", today: today)
        try p.add(title: "5 runs", in: thisWeek.shifted(by: 2), parentId: "m1", id: "w3", today: today)
        try p.add(title: "5k", in: thisDay, parentId: "w1", id: "d1", today: today)
        try p.add(title: "Intervals", in: thisDay.shifted(by: 1), parentId: "w1", id: "d2", today: today)
        return p
    }

    func testDirectProgress() throws {
        var p = try tree()
        XCTAssertEqual(p.progress(of: "y"), Progress(done: 0, total: 2))
        XCTAssertEqual(p.progress(of: "m1"), Progress(done: 0, total: 3))
        XCTAssertEqual(p.progress(of: "d1"), Progress(done: 0, total: 0))

        try p.complete("w1", on: today)
        try p.complete("w2", on: today)
        XCTAssertEqual(p.progress(of: "m1"), Progress(done: 2, total: 3))
        XCTAssertEqual(p.progress(of: "m1").fraction, 2.0 / 3.0, accuracy: 1e-9)
        XCTAssertFalse(p.progress(of: "m1").isComplete)
        try p.complete("w3", on: today)
        XCTAssertTrue(p.progress(of: "m1").isComplete)
        try p.reopen("w3")
        XCTAssertEqual(p.progress(of: "m1"), Progress(done: 2, total: 3))
    }

    func testDeepProgressCountsEveryLevelBelow() throws {
        var p = try tree()
        XCTAssertEqual(p.deepProgress(of: "y"), Progress(done: 0, total: 7))
        try p.complete("d1", on: today)
        try p.complete("w1", on: today)
        XCTAssertEqual(p.deepProgress(of: "y"), Progress(done: 2, total: 7))
        XCTAssertEqual(p.deepProgress(of: "m1"), Progress(done: 2, total: 5))
        XCTAssertEqual(p.progress(of: "y"), Progress(done: 0, total: 2))
    }

    func testEmptyProgress() {
        XCTAssertEqual(Progress(done: 0, total: 0).fraction, 0)
        XCTAssertFalse(Progress(done: 0, total: 0).isComplete)
    }

    func testChildrenAndAncestors() throws {
        var p = try tree()
        try p.complete("w1", on: today)
        XCTAssertEqual(p.children(of: "m1").map(\.id), ["w2", "w3", "w1"])
        XCTAssertEqual(p.children(of: "y").map(\.id), ["m2", "m1"]) // earlier month first
        XCTAssertEqual(p.ancestors(of: "d2").map(\.id), ["w1", "m1", "y"])
        XCTAssertEqual(p.ancestors(of: "y").map(\.id), [])
        XCTAssertEqual(Set(p.descendants(of: "m1").map(\.id)), ["w1", "w2", "w3", "d1", "d2"])
    }
}

final class CompletingTests: XCTestCase {
    func testCompleteWithComment() throws {
        var p = Planner()
        try p.add(title: "Call mum", in: thisDay, id: "a", today: today)
        try p.complete("a", on: today, comment: "  Talked for an hour  ")
        XCTAssertEqual(p.task("a")?.completedOn, "2026-12-08")
        XCTAssertEqual(p.task("a")?.comment, "Talked for an hour")
        XCTAssertTrue(p.task("a")?.isDone == true)
    }

    func testCompleteWithoutCommentKeepsTheOldOne() throws {
        var p = Planner()
        try p.add(title: "Call mum", in: thisDay, id: "a", today: today)
        try p.setComment("a", "First note")
        try p.complete("a", on: today)
        XCTAssertEqual(p.task("a")?.comment, "First note")
    }

    func testReopenKeepsTheComment() throws {
        var p = Planner()
        try p.add(title: "Call mum", in: thisDay, id: "a", today: today)
        try p.complete("a", on: today, comment: "Done")
        try p.reopen("a")
        XCTAssertNil(p.task("a")?.completedOn)
        XCTAssertEqual(p.task("a")?.comment, "Done")
    }

    func testEditCommentAndRename() throws {
        var p = Planner()
        try p.add(title: "Call mum", in: thisDay, id: "a", today: today)
        try p.setComment("a", "New")
        try p.rename("a", to: "Call mum and dad")
        XCTAssertEqual(p.task("a")?.comment, "New")
        XCTAssertEqual(p.task("a")?.title, "Call mum and dad")
        try p.setComment("a", "")
        XCTAssertEqual(p.task("a")?.comment, "")
        XCTAssertThrowsError(try p.rename("a", to: " "))
        XCTAssertThrowsError(try p.setComment("a", String(repeating: "x", count: 2_001)))
    }

    func testUnknownTaskThrows() {
        var p = Planner()
        XCTAssertThrowsError(try p.complete("nope", on: today))
        XCTAssertThrowsError(try p.reopen("nope"))
        XCTAssertThrowsError(try p.setComment("nope", "x"))
        XCTAssertThrowsError(try p.rename("nope", to: "x"))
    }
}

final class DeletingTests: XCTestCase {
    private func tree() throws -> Planner {
        var p = Planner()
        try p.add(title: "Year", in: thisYear, id: "y", today: today)
        try p.add(title: "Month", in: thisMonth, parentId: "y", id: "m", today: today)
        try p.add(title: "Week", in: thisWeek, parentId: "m", id: "w", today: today)
        try p.add(title: "Day", in: thisDay, parentId: "w", id: "d", today: today)
        try p.add(title: "Other", in: thisDay, id: "o", today: today)
        return p
    }

    func testDeleteWithStepsRemovesEverythingBelow() throws {
        var p = try tree()
        XCTAssertEqual(p.delete("m", .withSteps), 3)
        XCTAssertEqual(p.tasks.map(\.id), ["y", "o"])
        XCTAssertEqual(p.progress(of: "y"), Progress(done: 0, total: 0))
        XCTAssertNoThrow(try p.validate())
    }

    func testDeleteKeepingStepsUnlinksThem() throws {
        var p = try tree()
        XCTAssertEqual(p.delete("m", .keepSteps), 1)
        XCTAssertEqual(p.tasks.map(\.id), ["y", "w", "d", "o"])
        XCTAssertNil(p.task("w")?.parentId)
        XCTAssertEqual(p.task("d")?.parentId, "w")
        XCTAssertNoThrow(try p.validate())
    }

    func testDeleteALeaf() throws {
        var p = try tree()
        XCTAssertEqual(p.delete("d", .withSteps), 1)
        XCTAssertEqual(p.progress(of: "w"), Progress(done: 0, total: 0))
    }

    func testDeleteUnknownDoesNothing() throws {
        var p = try tree()
        let before = p
        XCTAssertEqual(p.delete("nope", .withSteps), 0)
        XCTAssertEqual(p, before)
    }
}

final class LinkingAndMovingTests: XCTestCase {
    func testSetParent() throws {
        var p = Planner()
        try p.add(title: "Week", in: thisWeek, id: "w", today: today)
        try p.add(title: "Other week", in: thisWeek.shifted(by: 2), id: "w2", today: today)
        try p.add(title: "Day", in: thisDay, id: "d", today: today)
        try p.setParent("d", to: "w")
        XCTAssertEqual(p.progress(of: "w"), Progress(done: 0, total: 1))
        XCTAssertThrowsError(try p.setParent("d", to: "w2"))
        XCTAssertEqual(p.task("d")?.parentId, "w")
        try p.setParent("d", to: nil)
        XCTAssertNil(p.task("d")?.parentId)
    }

    func testMoveLeftOverDayToToday() throws {
        var p = Planner()
        try p.add(title: "Week", in: thisWeek, id: "w", today: today)
        try p.add(title: "Yesterday's job", in: thisDay.shifted(by: -1), parentId: "w", id: "d", today: today)
        try p.move("d", to: thisDay)
        XCTAssertEqual(p.task("d")?.start, "2026-12-08")
        XCTAssertEqual(p.task("d")?.parentId, "w") // same week, link kept
        XCTAssertEqual(p.leftOver(before: thisDay).count, 0)
        XCTAssertNoThrow(try p.validate())
    }

    func testMoveOutOfTheParentsPeriodUnlinks() throws {
        var p = Planner()
        try p.add(title: "Last week", in: thisWeek.shifted(by: -1), id: "w", today: today)
        try p.add(title: "Job", in: thisDay.shifted(by: -7), parentId: "w", id: "d", today: today)
        try p.move("d", to: thisDay)
        XCTAssertNil(p.task("d")?.parentId)
        XCTAssertNoThrow(try p.validate())
    }

    func testMovingAParentUnlinksStepsThatNoLongerFit() throws {
        var p = Planner()
        try p.add(title: "Week", in: thisWeek, id: "w", today: today)
        try p.add(title: "Mon", in: Period(.day, containing: day("2026-12-07")), parentId: "w", id: "d", today: today)
        try p.move("w", to: thisWeek.shifted(by: 1))
        XCTAssertNil(p.task("d")?.parentId)
        XCTAssertEqual(p.progress(of: "w"), Progress(done: 0, total: 0))
        XCTAssertNoThrow(try p.validate())
    }

    /// A week step of a month goal, moved from week 1 to week 2 of the month: still linked, still done.
    func testMoveAStepToAnotherWeekOfItsMonth() throws {
        var p = Planner()
        try p.add(title: "December goal", in: thisMonth, id: "m", today: today)
        let weeks = thisMonth.children
        XCTAssertEqual(weeks.first?.start.iso, "2026-11-30") // the week touching 1 December counts
        try p.add(title: "Week step", in: weeks[0], parentId: "m", id: "w", today: today)
        try p.complete("w", on: today, comment: "Good week")
        try p.move("w", to: weeks[1])
        XCTAssertEqual(p.task("w")?.start, weeks[1].start.iso)
        XCTAssertEqual(p.task("w")?.parentId, "m")
        XCTAssertEqual(p.task("w")?.comment, "Good week")
        XCTAssertTrue(p.task("w")?.isDone ?? false)
        XCTAssertEqual(p.progress(of: "m"), Progress(done: 1, total: 1))
        XCTAssertEqual(p.tasks(in: weeks[1]).map(\.id), ["w"])
        XCTAssertEqual(p.tasks(in: weeks[0]), [])
        let loaded = try PlannerCodec.decode(try PlannerCodec.encode(p))
        XCTAssertEqual(loaded, p)
    }

    func testMoveMustKeepTheLevel() throws {
        var p = Planner()
        try p.add(title: "Day", in: thisDay, id: "d", today: today)
        XCTAssertThrowsError(try p.move("d", to: thisWeek))
    }
}

final class ValidationTests: XCTestCase {
    private func task(_ id: String, _ level: Level = .day, start: String = "2026-12-08", parent: String? = nil,
                      title: String = "Task", completedOn: String? = nil) -> TaskItem {
        TaskItem(id: id, title: title, level: level, start: start, parentId: parent, completedOn: completedOn,
                 createdOn: "2026-12-08")
    }

    func testValidDocument() {
        let p = Planner(tasks: [task("w", .week, start: "2026-12-07"), task("d", parent: "w")])
        XCTAssertNoThrow(try p.validate())
    }

    func testRejectsBadDocuments() {
        let bad: [(String, [TaskItem])] = [
            ("duplicate id", [task("a"), task("a")]),
            ("empty id", [task("")]),
            ("empty title", [task("a", title: "")]),
            ("untrimmed title", [task("a", title: " a ")]),
            ("bad date", [task("a", start: "2026-02-30")]),
            ("week not on a Monday", [task("a", .week, start: "2026-12-08")]),
            ("month not on the 1st", [task("a", .month, start: "2026-12-08")]),
            ("bad completed date", [task("a", completedOn: "yesterday")]),
            ("missing parent", [task("a", parent: "zzz")]),
            ("parent wrong level", [task("m", .month, start: "2026-12-01"), task("d", parent: "m")]),
            ("parent elsewhere", [task("w", .week, start: "2026-11-30"), task("d", parent: "w")]),
        ]
        for (name, tasks) in bad {
            XCTAssertThrowsError(try Planner(tasks: tasks).validate(), name)
        }
    }

    func testRejectsNewerVersions() {
        var p = Planner()
        p.version = 2
        XCTAssertThrowsError(try p.validate()) {
            XCTAssertEqual(($0 as? PlannerError)?.message, "This was saved by a newer version of Lock in bb. Update the app first.")
        }
    }
}
