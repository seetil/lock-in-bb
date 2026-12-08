import XCTest
@testable import LockInCore

/// Whole flows the app goes through: planning across levels, saving, loading and restoring a backup.
final class IntegrationTests: XCTestCase {
    private let monday = day("2026-12-07")

    /// A year goal broken into months, weeks and days, worked through over a week with saves in between,
    /// the way the app saves after every change.
    func testPlanAWeekAndCheckInEachMorning() throws {
        var p = Planner()
        let year = Period(.year, containing: monday)
        let month = Period(.month, containing: monday)
        let week = Period(.week, containing: monday)
        try p.add(title: "Read 12 books", in: year, id: "y", today: monday)
        try p.add(title: "Finish book 12", in: month, parentId: "y", id: "m", today: monday)
        try p.add(title: "Read 100 pages", in: week, parentId: "m", id: "w", today: monday)
        for i in 0..<5 {
            try p.add(title: "Read 20 pages", in: Period(.day, containing: monday.adding(days: i)), parentId: "w",
                      id: "d\(i)", today: monday)
        }
        p = try roundTrip(p)

        // Mon–Wed done, Thu skipped, Fri done.
        for i in [0, 1, 2, 4] {
            let d = monday.adding(days: i)
            try p.complete("d\(i)", on: d, comment: i == 4 ? "Caught up on the train" : "")
            p = try roundTrip(p)
        }
        XCTAssertEqual(p.progress(of: "w"), Progress(done: 4, total: 5))
        XCTAssertEqual(p.deepProgress(of: "y"), Progress(done: 4, total: 7))

        // Saturday morning: Thursday's task is left over, move it to today and finish it.
        let saturday = Period(.day, containing: monday.adding(days: 5))
        XCTAssertEqual(p.leftOver(before: saturday).map(\.id), ["d3"])
        try p.move("d3", to: saturday)
        XCTAssertEqual(p.task("d3")?.parentId, "w")
        try p.complete("d3", on: saturday.start)
        XCTAssertTrue(p.progress(of: "w").isComplete)

        try p.complete("w", on: saturday.start, comment: "100 pages!")
        try p.complete("m", on: saturday.start)
        p = try roundTrip(p)
        XCTAssertEqual(p.progress(of: "y"), Progress(done: 1, total: 1))
        XCTAssertEqual(p.deepProgress(of: "y"), Progress(done: 7, total: 7))
        XCTAssertEqual(p.task("d4")?.comment, "Caught up on the train")
        XCTAssertEqual(p.task("w")?.comment, "100 pages!")
        XCTAssertEqual(p.leftOver(before: saturday), [])
    }

    func testDeleteThenSaveAndLoad() throws {
        var p = Planner()
        try p.add(title: "Month", in: Period(.month, containing: monday), id: "m", today: monday)
        try p.add(title: "Week", in: Period(.week, containing: monday), parentId: "m", id: "w", today: monday)
        try p.add(title: "Day", in: Period(.day, containing: monday), parentId: "w", id: "d", today: monday)
        p.delete("w", .keepSteps)
        p = try roundTrip(p)
        XCTAssertEqual(p.tasks.map(\.id), ["m", "d"])
        XCTAssertEqual(p.progress(of: "m"), Progress(done: 0, total: 0))
        p.delete("m", .withSteps)
        p = try roundTrip(p)
        XCTAssertEqual(p.tasks.map(\.id), ["d"])
    }

    func testSavedFileIsStableAndReadable() throws {
        var p = Planner()
        try p.add(title: "Gym", in: Period(.day, containing: monday), id: "a", today: monday)
        let first = try PlannerCodec.encode(p)
        let second = try PlannerCodec.encode(try PlannerCodec.decode(first))
        XCTAssertEqual(first, second)
        let text = String(decoding: first, as: UTF8.self)
        XCTAssertTrue(text.contains("\"start\":\"2026-12-07\""))
        XCTAssertTrue(text.contains("\"level\":\"day\""))
        XCTAssertTrue(text.contains("\"version\":1"))
    }

    func testLoadsAFileWrittenByHand() throws {
        // What an exported backup looks like; this must keep loading in future versions.
        let json = """
        {"version":1,"tasks":[
          {"id":"y","title":"Save £1,000","level":"year","start":"2027-01-01","comment":"","createdOn":"2026-12-08"},
          {"id":"m","title":"Save £100","level":"month","start":"2027-01-01","parentId":"y",
           "completedOn":"2027-01-31","comment":"Easy month","createdOn":"2026-12-08"}
        ]}
        """
        let p = try PlannerCodec.decode(Data(json.utf8))
        XCTAssertEqual(p.progress(of: "y"), Progress(done: 1, total: 1))
        XCTAssertEqual(p.task("m")?.comment, "Easy month")
        XCTAssertNil(p.task("y")?.parentId)
    }

    func testRejectsDamagedOrForeignFiles() {
        let samples: [String] = [
            "",
            "not json",
            "{}",
            "{\"version\":1}",
            "{\"version\":2,\"tasks\":[]}",
            "{\"version\":1,\"tasks\":[{\"id\":\"a\",\"title\":\"x\",\"level\":\"fortnight\",\"start\":\"2026-12-07\",\"comment\":\"\",\"createdOn\":\"2026-12-07\"}]}",
            "{\"version\":1,\"tasks\":[{\"id\":\"a\",\"title\":\"x\",\"level\":\"day\",\"start\":\"2026-12-07\",\"parentId\":\"gone\",\"comment\":\"\",\"createdOn\":\"2026-12-07\"}]}",
        ]
        for s in samples {
            XCTAssertThrowsError(try PlannerCodec.decode(Data(s.utf8)), s)
        }
        XCTAssertThrowsError(try PlannerCodec.decode(Data(count: PlannerCodec.maxFileBytes + 1)))
    }

    func testEncodeRefusesAnInvalidDocument() {
        let bad = Planner(tasks: [TaskItem(id: "a", title: "x", level: .day, start: "2026-12-07", parentId: "gone",
                                           createdOn: "2026-12-07")])
        XCTAssertThrowsError(try PlannerCodec.encode(bad))
    }

    func testLargePlannerRoundTrips() throws {
        var p = Planner()
        let start = day("2026-01-01")
        try p.add(title: "Year", in: Period(.year, containing: start), id: "y", today: start)
        for m in 0..<12 {
            let month = Period(.month, containing: Day.first(year: 2026, month: m + 1))
            try p.add(title: "Month \(m)", in: month, parentId: "y", id: "m\(m)", today: start)
            for (wi, week) in month.children.enumerated() {
                try p.add(title: "Week \(wi)", in: week, parentId: "m\(m)", id: "m\(m)w\(wi)", today: start)
                for d in week.children {
                    try p.add(title: "Day", in: d, parentId: "m\(m)w\(wi)", id: "m\(m)w\(wi)\(d.start.iso)", today: start)
                }
            }
        }
        let loaded = try roundTrip(p)
        XCTAssertEqual(loaded, p)
        XCTAssertEqual(loaded.progress(of: "y").total, 12)
        XCTAssertGreaterThan(loaded.deepProgress(of: "y").total, 400)
    }

    private func roundTrip(_ p: Planner, file: StaticString = #file, line: UInt = #line) throws -> Planner {
        let loaded = try PlannerCodec.decode(try PlannerCodec.encode(p))
        XCTAssertEqual(loaded, p, file: file, line: line)
        return loaded
    }
}
