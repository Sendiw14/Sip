import Foundation

/// Day keys ("yyyy-MM-dd") for bucketing entries (section 8.3, G-11).
public enum DayBucketing {
    /// The day an instant belongs to when the day starts at `dayStartMinutes` local time.
    /// Uses local wall-clock components, so DST changes never move an entry to the wrong day.
    public static func dayKey(for instant: Date, timeZone: TimeZone, dayStartMinutes: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
        let minuteOfDay = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        var date = civilDate(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
        if minuteOfDay < dayStartMinutes {
            date = addingDays(-1, to: date)
        }
        return format(date)
    }

    /// Adds whole days to a key. Key arithmetic is pure calendar maths in UTC.
    public static func key(_ key: String, addingDays days: Int) -> String {
        guard let date = parse(key) else { return key }
        return format(addingDays(days, to: date))
    }

    /// Whole days from `from` to `to`.
    public static func days(from: String, to: String) -> Int {
        guard let a = parse(from), let b = parse(to) else { return 0 }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }

    /// Noon UTC on the key's date, for formatting labels without time zone drift.
    public static func date(for key: String) -> Date? { parse(key) }

    /// Weekday of a key, 1 = Sunday ... 7 = Saturday.
    public static func weekday(of key: String) -> Int {
        guard let date = parse(key) else { return 1 }
        return utcCalendar.component(.weekday, from: date)
    }

    // MARK: - Private

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    private static func civilDate(year: Int, month: Int, day: Int) -> Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: 12)
        return utcCalendar.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }

    private static func addingDays(_ days: Int, to date: Date) -> Date {
        utcCalendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    private static func format(_ date: Date) -> String {
        let p = utcCalendar.dateComponents([.year, .month, .day], from: date)
        let y = p.year ?? 1970, m = p.month ?? 1, d = p.day ?? 1
        return "\(y)-\(m < 10 ? "0" : "")\(m)-\(d < 10 ? "0" : "")\(d)"
    }

    private static func parse(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return civilDate(year: parts[0], month: parts[1], day: parts[2])
    }
}
