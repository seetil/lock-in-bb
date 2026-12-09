import XCTest
@testable import LockInCore

// Dates used below:
//   Tue 2026-12-08 is in the week Mon 2026-12-07 … Sun 2026-12-13.
//   Fri 2027-01-01 is in the week Mon 2026-12-28 … Sun 2027-01-03.
//   2028 is a leap year.

func day(_ iso: String, file: StaticString = #file, line: UInt = #line) -> Day {
    guard let d = Day(iso: iso) else {
        XCTFail("bad test date \(iso)", file: file, line: line)
        return Day(ordinal: 0)
    }
    return d
}

final class DayTests: XCTestCase {
    func testParsesOnlyRealDates() {
        XCTAssertNotNil(Day(iso: "2028-02-29"))
        XCTAssertNil(Day(iso: "2027-02-29"))
        XCTAssertNil(Day(iso: "2027-13-01"))
        XCTAssertNil(Day(iso: "2027-1-01"))
        XCTAssertNil(Day(iso: "27-01-01xx"))
        XCTAssertNil(Day(iso: ""))
    }

    func testIsoRoundTrip() {
        for iso in ["1970-01-01", "2026-12-08", "2028-02-29", "2099-12-31"] {
            XCTAssertEqual(day(iso).iso, iso)
        }
    }

    func testParts() {
        let d = day("2028-02-29")
        XCTAssertEqual(d.year, 2028)
        XCTAssertEqual(d.month, 2)
        XCTAssertEqual(d.dayOfMonth, 29)
        XCTAssertEqual(day("2026-12-07").weekdayIndexFromMonday, 0)
        XCTAssertEqual(day("2026-12-13").weekdayIndexFromMonday, 6)
    }

    func testFirstOfMonthRollsOver() {
        XCTAssertEqual(Day.first(year: 2026, month: 12), day("2026-12-01"))
        XCTAssertEqual(Day.first(year: 2026, month: 13), day("2027-01-01"))
        XCTAssertEqual(Day.first(year: 2026, month: 0), day("2025-12-01"))
        XCTAssertEqual(Day.first(year: 2026, month: -11), day("2025-01-01"))
        XCTAssertEqual(Day.first(year: 2026, month: -12), day("2024-12-01"))
        XCTAssertEqual(Day.first(year: 2026, month: 26), day("2028-02-01"))
    }

    func testFromDateUsesTheGivenTimeZone() {
        // 23:30 UTC on 8 Dec is already 9 Dec in Tokyo.
        let moment = Date(timeIntervalSince1970: Double(day("2026-12-08").ordinal) * 86_400 + 23.5 * 3_600)
        XCTAssertEqual(Day(date: moment, in: TimeZone(identifier: "UTC")!), day("2026-12-08"))
        XCTAssertEqual(Day(date: moment, in: TimeZone(identifier: "Asia/Tokyo")!), day("2026-12-09"))
    }

    func testText() {
        XCTAssertEqual(day("2026-12-08").weekdayText, "Tue\u{00A0}8\u{00A0}Dec")
        XCTAssertEqual(day("2026-12-08").shortText, "8\u{00A0}Dec")
        XCTAssertEqual(day("2026-12-08").longText, "Tuesday 8 December")
        XCTAssertEqual(day("2027-03-01").monthText, "March")
        XCTAssertEqual(day("2027-03-01").monthYearText, "March 2027")
    }
}

final class LevelTests: XCTestCase {
    func testParentsAndChildren() {
        XCTAssertEqual(Level.day.parent, .week)
        XCTAssertEqual(Level.week.parent, .month)
        XCTAssertEqual(Level.month.parent, .year)
        XCTAssertNil(Level.year.parent)
        XCTAssertEqual(Level.year.child, .month)
        XCTAssertNil(Level.day.child)
        for l in Level.allCases {
            if let p = l.parent { XCTAssertEqual(p.child, l) }
        }
        XCTAssertTrue(Level.day < .year)
    }
}

final class PeriodTests: XCTestCase {
    func testDay() {
        let p = Period(.day, containing: day("2026-12-08"))
        XCTAssertEqual(p.start, day("2026-12-08"))
        XCTAssertEqual(p.end, day("2026-12-08"))
        XCTAssertEqual(p.days, 1)
    }

    func testWeekRunsMondayToSunday() {
        for iso in ["2026-12-07", "2026-12-08", "2026-12-13"] {
            let p = Period(.week, containing: day(iso))
            XCTAssertEqual(p.start, day("2026-12-07"), iso)
            XCTAssertEqual(p.end, day("2026-12-13"), iso)
        }
        let newYear = Period(.week, containing: day("2027-01-01"))
        XCTAssertEqual(newYear.start, day("2026-12-28"))
        XCTAssertEqual(newYear.end, day("2027-01-03"))
    }

    func testMonth() {
        XCTAssertEqual(Period(.month, containing: day("2026-12-08")).start, day("2026-12-01"))
        XCTAssertEqual(Period(.month, containing: day("2026-12-08")).end, day("2026-12-31"))
        XCTAssertEqual(Period(.month, containing: day("2027-02-14")).days, 28)
        XCTAssertEqual(Period(.month, containing: day("2028-02-14")).days, 29)
        XCTAssertEqual(Period(.month, containing: day("2027-04-30")).end, day("2027-04-30"))
    }

    func testYear() {
        let p = Period(.year, containing: day("2026-07-19"))
        XCTAssertEqual(p.start, day("2026-01-01"))
        XCTAssertEqual(p.end, day("2026-12-31"))
        XCTAssertEqual(Period(.year, containing: day("2028-03-01")).days, 366)
    }

    func testShifting() {
        XCTAssertEqual(Period(.day, containing: day("2026-12-31")).shifted(by: 1).start, day("2027-01-01"))
        XCTAssertEqual(Period(.week, containing: day("2026-12-08")).shifted(by: 3).start, day("2026-12-28"))
        XCTAssertEqual(Period(.week, containing: day("2026-12-08")).shifted(by: -1).start, day("2026-11-30"))
        let dec = Period(.month, containing: day("2026-12-08"))
        XCTAssertEqual(dec.shifted(by: 1).start, day("2027-01-01"))
        XCTAssertEqual(dec.shifted(by: 2).end, day("2027-02-28"))
        XCTAssertEqual(dec.shifted(by: -12).start, day("2025-12-01"))
        XCTAssertEqual(dec.shifted(by: 14).days, 29)
        XCTAssertEqual(Period(.year, containing: day("2026-12-08")).shifted(by: -1).start, day("2025-01-01"))
    }

    func testShiftingThereAndBack() {
        for level in Level.allCases {
            let p = Period(level, containing: day("2026-12-08"))
            for n in [-25, -13, -12, -1, 0, 1, 12, 13, 25] {
                XCTAssertEqual(p.shifted(by: n).shifted(by: -n), p, "\(level) \(n)")
            }
        }
    }

    func testNeighboursTouchWithNoGap() {
        for level in Level.allCases {
            var p = Period(level, containing: day("2026-01-15"))
            for _ in 0..<40 {
                let next = p.shifted(by: 1)
                XCTAssertEqual(next.start, p.end.adding(days: 1), "\(level) after \(p.start)")
                p = next
            }
        }
    }

    func testOverlaps() {
        let dec = Period(.month, containing: day("2026-12-08"))
        XCTAssertTrue(dec.overlaps(Period(.week, containing: day("2026-12-31"))))  // 28 Dec – 3 Jan
        XCTAssertTrue(dec.overlaps(Period(.week, containing: day("2026-11-30"))))  // 30 Nov – 6 Dec
        XCTAssertFalse(dec.overlaps(Period(.week, containing: day("2026-11-29")))) // 23 – 29 Nov
        XCTAssertFalse(dec.overlaps(Period(.week, containing: day("2027-01-04"))))
        XCTAssertTrue(dec.overlaps(dec))
    }

    func testChildren() {
        let week = Period(.week, containing: day("2026-12-08"))
        XCTAssertEqual(week.children.map(\.start), (0..<7).map { day("2026-12-07").adding(days: $0) })

        // December 2026 touches five weeks: 30 Nov … 28 Dec.
        let dec = Period(.month, containing: day("2026-12-08"))
        XCTAssertEqual(dec.children.map(\.start.iso), ["2026-11-30", "2026-12-07", "2026-12-14", "2026-12-21", "2026-12-28"])
        XCTAssertTrue(dec.children.allSatisfy { $0.level == .week && $0.overlaps(dec) })

        let year = Period(.year, containing: day("2027-06-01"))
        XCTAssertEqual(year.children.count, 12)
        XCTAssertEqual(year.children.first?.start, day("2027-01-01"))
        XCTAssertEqual(year.children.last?.start, day("2027-12-01"))

        XCTAssertTrue(Period(.day, containing: day("2026-12-08")).children.isEmpty)
    }

    func testChildrenOfAMonthStartingOnMonday() {
        // February 2027 starts on a Monday and is exactly four weeks.
        let feb = Period(.month, containing: day("2027-02-10"))
        XCTAssertEqual(feb.children.map(\.start.iso), ["2027-02-01", "2027-02-08", "2027-02-15", "2027-02-22"])
    }

    func testTitles() {
        let today = day("2026-12-08")
        let d = Period(.day, containing: today)
        XCTAssertEqual(d.title(today: today), "Today")
        XCTAssertEqual(d.shifted(by: 1).title(today: today), "Tomorrow")
        XCTAssertEqual(d.shifted(by: -1).title(today: today), "Yesterday")
        XCTAssertEqual(d.shifted(by: -3).title(today: today), "Sat\u{00A0}5\u{00A0}Dec")

        let w = Period(.week, containing: today)
        XCTAssertEqual(w.title(today: today), "This week")
        XCTAssertEqual(w.shifted(by: 1).title(today: today), "Next week")
        XCTAssertEqual(w.shifted(by: -1).title(today: today), "Last week")
        XCTAssertEqual(w.shifted(by: -2).title(today: today), "23\u{00A0}Nov – 29\u{00A0}Nov")
        XCTAssertEqual(w.dateText, "Mon\u{00A0}7\u{00A0}Dec – Sun\u{00A0}13\u{00A0}Dec")

        let m = Period(.month, containing: today)
        XCTAssertEqual(m.title(today: today), "This month")
        XCTAssertEqual(m.shifted(by: 3).title(today: today), "March 2027")
        XCTAssertEqual(m.dateText, "December 2026")

        let y = Period(.year, containing: today)
        XCTAssertEqual(y.title(today: today), "This year")
        XCTAssertEqual(y.shifted(by: 1).title(today: today), "2027")
    }

    func testShortNames() {
        XCTAssertEqual(Period(.week, containing: day("2026-12-08")).shortName, "w/c 7\u{00A0}Dec")
        XCTAssertEqual(Period(.month, containing: day("2026-12-08")).shortName, "December")
        XCTAssertEqual(Period(.year, containing: day("2026-12-08")).shortName, "2026")
    }
}

final class LocalDateTests: XCTestCase {
    func testLocalDateRoundTripsInEveryTimeZone() {
        let zones = ["Europe/London", "America/Los_Angeles", "Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kolkata"]
        let days = ["2026-03-29", "2026-10-25", "2026-12-31", "2027-01-01", "2028-02-29"].map { day($0) }
        for z in zones {
            let tz = TimeZone(identifier: z)!
            for d in days {
                XCTAssertEqual(Day(date: d.localDate(in: tz), in: tz), d, "\(d) in \(z)")
            }
        }
    }
}

