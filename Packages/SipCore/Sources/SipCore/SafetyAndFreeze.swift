import Foundation

/// Health-safety check for screen 69 (section 8.5). Thresholds are `[sample]` and need expert review.
public enum SafetyLimiter {
    public static let windowSeconds = Constant(3 * 3_600.0, .sample)
    public static let windowLimitML = Constant(4_000, .sample)
    public static let doctorOverPercent = Constant(10, .sample)

    /// True when counted intake inside any rolling three hours exceeds the limit,
    /// or today's counted total exceeds a doctor limit by more than 10%.
    public static func trips(_ entries: [DrinkEntry], doctorLimitML: Int? = nil, countedToday: Int? = nil) -> Bool {
        if let limit = doctorLimitML, let today = countedToday,
           today * 100 > limit * (100 + doctorOverPercent.value) { return true }
        let sorted = entries.sorted { $0.loggedAt < $1.loggedAt }
        var start = 0, sum = 0
        for (end, entry) in sorted.enumerated() {
            sum += entry.countedML
            while entry.loggedAt.timeIntervalSince(sorted[start].loggedAt) > windowSeconds.value {
                sum -= sorted[start].countedML
                start += 1
            }
            _ = end
            if sum > windowLimitML.value { return true }
        }
        return false
    }

    /// Counted ml in the three hours ending at `now`, for the copy on 69.
    public static func lastWindowML(_ entries: [DrinkEntry], now: Date) -> Int {
        entries.filter { now.timeIntervalSince($0.loggedAt) <= windowSeconds.value && $0.loggedAt <= now }
            .reduce(0) { $0 + $1.countedML }
    }
}

/// Streak freezes (section 8.4): one granted each Monday, at most one banked.
/// A freeze covers a day below 80% when the streak was alive the day before,
/// either because the person used it (24) or automatically when `autoFreeze` is on.
public enum FreezeEngine {
    public static let bankCap = Constant(1, .sample)

    public struct Result: Sendable, Equatable {
        public let frozenKeys: Set<String>
        public let freezesLeft: Int
    }

    /// `days` are contiguous, oldest first, and the last is today (never frozen automatically).
    public static func apply(_ days: [DayStatus], manual: Set<String>, auto: Bool) -> Result {
        var bank = 0
        var frozen = Set<String>()
        var alive = false
        for (index, day) in days.enumerated() {
            if DayBucketing.weekday(of: day.dayKey) == 2 { bank = min(bankCap.value, bank + 1) }
            let isToday = index == days.count - 1
            if day.countsForStreak {
                alive = true
            } else if isToday {
                if manual.contains(day.dayKey), bank > 0 { frozen.insert(day.dayKey); bank -= 1 }
            } else if alive, bank > 0, auto || manual.contains(day.dayKey) {
                frozen.insert(day.dayKey)
                bank -= 1
            } else {
                alive = false
            }
        }
        return Result(frozenKeys: frozen, freezesLeft: bank)
    }
}
