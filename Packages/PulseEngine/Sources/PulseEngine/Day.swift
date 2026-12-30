import Foundation

/// A calendar day as the person lived it. Plain integer math, so time zones and clock changes can't shift it.
public struct Day: Hashable, Comparable, Sendable, Codable, CodingKeyRepresentable, CustomStringConvertible {
    /// Days since January 1, 1970.
    public let n: Int
    public init(_ n: Int) { self.n = n }

    public init(year: Int, month: Int, day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        n = era * 146_097 + doe - 719_468
    }

    public init(_ date: Date, _ calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    public var ymd: (year: Int, month: Int, day: Int) {
        let z = n + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }

    public var year: Int { ymd.year }
    public var month: Int { ymd.month }
    /// 1 is Monday, 7 is Sunday.
    public var weekday: Int { ((n + 3) % 7 + 7) % 7 + 1 }
    public var isWeekend: Bool { weekday >= 6 }
    /// Monday of this week.
    public var weekStart: Day { self - (weekday - 1) }
    public var monthStart: Day { let c = ymd; return Day(year: c.year, month: c.month, day: 1) }
    public var nextMonthStart: Day {
        let c = ymd
        return c.month == 12 ? Day(year: c.year + 1, month: 1, day: 1) : Day(year: c.year, month: c.month + 1, day: 1)
    }

    public func date(_ calendar: Calendar, hour: Int = 0, minute: Int = 0) -> Date {
        let c = ymd
        return calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: hour, minute: minute)) ?? Date(timeIntervalSince1970: Double(n) * 86_400)
    }

    public static func < (a: Day, b: Day) -> Bool { a.n < b.n }
    public static func + (a: Day, b: Int) -> Day { Day(a.n + b) }
    public static func - (a: Day, b: Int) -> Day { Day(a.n - b) }
    public static func - (a: Day, b: Day) -> Int { a.n - b.n }

    public init(from decoder: Decoder) throws { n = try decoder.singleValueContainer().decode(Int.self) }
    public func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(n) }
    public var codingKey: CodingKey { DayCodingKey(intValue: n) }
    public init?<T: CodingKey>(codingKey: T) { guard let v = Int(codingKey.stringValue) else { return nil }; n = v }

    public var description: String { let c = ymd; return String(format: "%04d-%02d-%02d", c.year, c.month, c.day) }
    public init?(iso: String) {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
        self.init(year: p[0], month: p[1], day: p[2])
    }
}

struct DayCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int? { Int(stringValue) }
    init(intValue: Int) { stringValue = String(intValue) }
    init?(stringValue: String) { self.stringValue = stringValue }
}

/// Days from a up to and including b.
public func days(_ a: Day, _ b: Day) -> [Day] { a > b ? [] : (a.n...b.n).map(Day.init) }

public extension Calendar {
    /// Minutes since midnight, in this calendar's time zone.
    func minuteOfDay(_ date: Date) -> Int {
        let c = dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
