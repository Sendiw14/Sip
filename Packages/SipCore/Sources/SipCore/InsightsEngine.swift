import Foundation

public struct PeriodSummary: Sendable, Equatable {
    public let days: [DayStatus]
    public let averageML: Int
    public let previousAverageML: Int?
    public let goalDays: Int
}

/// Aggregates for Insights and Month (section 8.7).
public enum InsightsEngine {
    /// `history` is contiguous, oldest first. Returns the `length` days ending at `endKey`.
    public static func window(_ history: [DayStatus], endingAt endKey: String, length: Int, goalML: Int) -> [DayStatus] {
        let byKey = Dictionary(history.map { ($0.dayKey, $0) }, uniquingKeysWith: { a, _ in a })
        return (0..<length).map { offset in
            let key = DayBucketing.key(endKey, addingDays: offset - length + 1)
            return byKey[key] ?? DayStatus(dayKey: key, countedML: 0, goalML: goalML)
        }
    }

    /// Averages only over days up to `todayKey` that are on or after the first logged day.
    public static func summary(_ history: [DayStatus], endingAt endKey: String, length: Int,
                               goalML: Int, firstKey: String?, todayKey: String) -> PeriodSummary {
        let days = window(history, endingAt: endKey, length: length, goalML: goalML)
        let previous = window(history, endingAt: DayBucketing.key(endKey, addingDays: -length), length: length, goalML: goalML)
        func average(_ list: [DayStatus]) -> Int? {
            let eligible = list.filter { day in
                guard let first = firstKey else { return false }
                return day.dayKey >= first && day.dayKey <= todayKey
            }
            guard !eligible.isEmpty else { return nil }
            return eligible.reduce(0) { $0 + $1.countedML } / eligible.count
        }
        return PeriodSummary(days: days, averageML: average(days) ?? 0,
                             previousAverageML: average(previous),
                             goalDays: days.filter(\.isGoalDay).count)
    }

    /// Five heat levels: 0 none, 1 under 50%, 2 under 80%, 3 under 100%, 4 goal.
    public static func heatLevel(_ day: DayStatus) -> Int {
        guard day.countedML > 0 else { return 0 }
        switch day.percent {
        case ..<50: return 1
        case ..<80: return 2
        case ..<100: return 3
        default: return 4
        }
    }

    /// The three-hour bucket of the waking day where intake falls furthest below an even spread,
    /// if it is under 70% of its expected share. Needs `minDaysForDip` days of data.
    public static func dip(_ entries: [DrinkEntry], daysOfData: Int, wakeHour: Int = 7, bedHour: Int = 23) -> (startHour: Int, endHour: Int)? {
        guard daysOfData >= SipConfig.minDaysForDip.value else { return nil }
        let buckets = stride(from: wakeHour, through: bedHour - 3, by: 3).map { $0 }
        let total = entries.reduce(0) { $0 + $1.countedML }
        guard total > 0, !buckets.isEmpty else { return nil }
        let wakingHours = Double(bedHour - wakeHour)
        var worst: (Int, Double)?
        for start in buckets {
            let end = start + 3
            let actual = Double(entries.filter { $0.localHour >= start && $0.localHour < end }.reduce(0) { $0 + $1.countedML }) / Double(total)
            let expected = Double(end - start) / wakingHours
            let ratio = actual / expected
            if ratio < 0.7, ratio < (worst?.1 ?? .infinity) { worst = (start, ratio) }
        }
        return worst.map { ($0.0, $0.0 + 3) }
    }
}
