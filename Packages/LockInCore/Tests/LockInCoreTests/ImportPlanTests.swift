import XCTest
@testable import LockInCore

private let today = day("2026-12-09")

final class ImportPlanTests: XCTestCase {
    private func plan() throws -> Planner {
        var p = Planner()
        let year = Period(.year, containing: day("2027-01-01"))
        let jan = Period(.month, containing: day("2027-01-01"))
        try p.add(title: "Phase 1", in: year, id: "p1", today: today)
        try p.setWhy("p1", "Embedded C basics")
        try p.add(title: "January", in: jan, length: 2, parentId: "p1", id: "jan", today: today)
        try p.add(title: "Week 1", in: Period(.week, containing: day("2027-01-04")), parentId: "jan", id: "w1", today: today)
        try p.complete("w1", on: today, comment: "Done in the plan file")
        return p
    }

    func testAddsToExistingTasksWithNewIdsAndKeepsLinks() throws {
        var mine = Planner()
        try mine.add(title: "My own task", in: Period(.day, containing: today), id: "p1", today: today)
        try mine.setFocus("p1", today: today)
        var n = 0
        let added = try mine.importPlan(try plan()) { n += 1; return "new\(n)" }
        XCTAssertEqual(added, 3)
        XCTAssertEqual(mine.tasks.count, 4)
        XCTAssertEqual(mine.task("p1")?.title, "My own task") // existing task untouched despite the same id in the plan
        XCTAssertEqual(mine.focus, Focus(day: today.iso, taskId: "p1"))
        let phase = try XCTUnwrap(mine.tasks.first { $0.title == "Phase 1" })
        let jan = try XCTUnwrap(mine.tasks.first { $0.title == "January" })
        let week = try XCTUnwrap(mine.tasks.first { $0.title == "Week 1" })
        XCTAssertEqual(jan.parentId, phase.id)
        XCTAssertEqual(week.parentId, jan.id)
        XCTAssertEqual(phase.why, "Embedded C basics")
        XCTAssertEqual(jan.length, 2)
        XCTAssertFalse(week.isDone)
        XCTAssertEqual(week.comment, "")
        XCTAssertNoThrow(try mine.validate())
    }

    func testIdsThatClashAreSkipped() throws {
        var mine = Planner()
        try mine.add(title: "Mine", in: Period(.day, containing: today), id: "taken", today: today)
        var ids = ["taken", "a", "b", "c"]
        try mine.importPlan(try plan()) { ids.removeFirst() }
        XCTAssertEqual(Set(mine.tasks.map(\.id)), ["taken", "a", "b", "c"])
    }

    func testImportingTwiceAddsTwice() throws {
        var mine = Planner()
        try mine.importPlan(try plan())
        try mine.importPlan(try plan())
        XCTAssertEqual(mine.tasks.filter { $0.title == "Phase 1" }.count, 2)
        XCTAssertNoThrow(try mine.validate())
    }

    func testTooManyTasksChangesNothing() throws {
        var big = Planner(tasks: (0..<(Planner.maxTasks - 1)).map {
            TaskItem(id: "t\($0)", title: "T", level: .day, start: today.iso, createdOn: today.iso)
        })
        XCTAssertThrowsError(try big.importPlan(try plan()))
        XCTAssertEqual(big.tasks.count, Planner.maxTasks - 1)
    }

    func testAPlanFileSavedAsJSONImports() throws {
        let json = """
        {"version":1,"tasks":[
          {"id":"y","title":"Phase 1","level":"year","start":"2027-01-01","comment":"","createdOn":"2026-12-09","why":"Basics"},
          {"id":"m","title":"Jan","level":"month","start":"2027-01-01","parentId":"y","comment":"","createdOn":"2026-12-09"},
          {"id":"w","title":"Aug prep","level":"week","start":"2027-01-04","parentId":"m","comment":"","createdOn":"2026-12-09","span":2}
        ]}
        """
        var mine = Planner()
        XCTAssertEqual(try mine.importPlan(try PlannerCodec.decode(Data(json.utf8))), 3)
        XCTAssertEqual(mine.tasks.first { $0.title == "Aug prep" }?.length, 2)
    }
}
