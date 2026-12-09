import Foundation

/// A calendar date with no time or time zone, stored as an ISO "yyyy-MM-dd" string.
/// All maths uses a fixed UTC calendar, so results never depend on the phone's time zone or daylight saving.
public struct Day: Comparable, Hashable, Codable, CustomStringConvertible {
    /// Days since 1970-01-01.
    public let ordinal: Int

    public init(ordinal: Int) { self.ordinal = ordinal }

    public init?(iso: String) {
        // Strictly "yyyy-MM-dd": ten ASCII characters, digits apart from the two dashes.
        let chars = Array(iso.utf8)
        guard chars.count == 10, chars[4] == UInt8(ascii: "-"), chars[7] == UInt8(ascii: "-"),
              chars.enumerated().allSatisfy({ $0.offset == 4 || $0.offset == 7 || (48...57).contains($0.element) }) else { return nil }
        let parts = iso.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1900...2200).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        var comps = DateComponents()
        comps.year = y; comps.month = m; comps.day = d
        guard let date = Day.calendar.date(from: comps),
              Day.calendar.component(.day, from: date) == d else { return nil }
        ordinal = Int((date.timeIntervalSince1970 / 86_400).rounded())
    }

    /// Today (or another moment) as a date in the phone's time zone.
    public init(date: Date, in timeZone: TimeZone = .current) {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        let c = local.dateComponents([.year, .month, .day], from: date)
        var comps = DateComponents()
        comps.year = c.year; comps.month = c.month; comps.day = c.day
        let utc = Day.calendar.date(from: comps) ?? date
        ordinal = Int((utc.timeIntervalSince1970 / 86_400).rounded())
    }

    /// Midday on this date in the given time zone, for date pickers. `Day(date:in:)` turns it back into this day.
    public func localDate(in timeZone: TimeZone = .current) -> Date {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = dayOfMonth; comps.hour = 12
        return local.date(from: comps) ?? date
    }

    /// The 1st of a month. `month` may be outside 1–12: it rolls over into the next or previous year.
    public static func first(year: Int, month: Int) -> Day {
        let index = year * 12 + (month - 1)
        let y = index >= 0 ? index / 12 : -((-index + 11) / 12)
        let m = index - y * 12 + 1
        var comps = DateComponents()
        comps.year = y; comps.month = m; comps.day = 1
        let date = Day.calendar.date(from: comps) ?? Date(timeIntervalSince1970: 0)
        return Day(ordinal: Int((date.timeIntervalSince1970 / 86_400).rounded()))
    }

    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    var date: Date { Date(timeIntervalSince1970: Double(ordinal) * 86_400) }

    private var components: DateComponents { Day.calendar.dateComponents([.year, .month, .day], from: date) }

    public var year: Int { components.year ?? 1970 }
    /// 1–12.
    public var month: Int { components.month ?? 1 }
    public var dayOfMonth: Int { components.day ?? 1 }

    /// 0 on Mondays … 6 on Sundays. 1970-01-01 was a Thursday.
    public var weekdayIndexFromMonday: Int { ((ordinal + 3) % 7 + 7) % 7 }
    /// The Monday of this day's Monday–Sunday week.
    public var weekStart: Day { Day(ordinal: ordinal - weekdayIndexFromMonday) }

    public var iso: String { String(format: "%04d-%02d-%02d", year, month, dayOfMonth) }
    public var description: String { iso }

    public func adding(days n: Int) -> Day { Day(ordinal: ordinal + n) }

    public static func < (a: Day, b: Day) -> Bool { a.ordinal < b.ordinal }
    public static func - (a: Day, b: Day) -> Int { a.ordinal - b.ordinal }

    // MARK: - Text

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = format
        return f
    }

    private static let short = formatter("d MMM")
    private static let weekdayShort = formatter("EEE d MMM")
    private static let long = formatter("EEEE d MMMM")
    private static let monthLong = formatter("MMMM")
    private static let monthYearLong = formatter("MMMM yyyy")

    /// "25 Jan" (with a non-breaking space so it never wraps).
    public var shortText: String { Day.short.string(from: date).replacingOccurrences(of: " ", with: "\u{00A0}") }
    /// "Mon 25 Jan".
    public var weekdayText: String { Day.weekdayShort.string(from: date).replacingOccurrences(of: " ", with: "\u{00A0}") }
    /// "Saturday 2 January".
    public var longText: String { Day.long.string(from: date) }
    /// "January".
    public var monthText: String { Day.monthLong.string(from: date) }
    /// "January 2027".
    public var monthYearText: String { Day.monthYearLong.string(from: date) }
}
