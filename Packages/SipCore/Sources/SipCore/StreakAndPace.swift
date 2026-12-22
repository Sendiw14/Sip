import Foundation

/// Streaks (section 8.4). A day counts at 80% or more; a frozen day keeps the streak alive and adds nothing.
public enum StreakEngine {
    /// `days` are contiguous, oldest first, and the last one is today.
    public static func currentStreak(_ days: [DayStatus]) -> Int {
        guard let today = days.last else { return 0 }
        var count = today.countsForStreak ? 1 : 0
        for day in days.dropLast().reversed() {
            if day.countsForStreak { count += 1 } else if day.frozen { continue } else { break }
        }
        return count
    }

    /// Longest run of days meeting `predicate`, for "best streak" and goal-streak unlocks.
    public static func longestRun(_ days: [DayStatus], where predicate: (DayStatus) -> Bool) -> Int {
        var best = 0, run = 0
        for day in days {
            run = predicate(day) ? run + 1 : 0
            best = max(best, run)
        }
        return best
    }

    /// Minimum ml to reach the streak mark, rounded up to a quick-add size (C-05).
    public static func neededForStreak(countedML: Int, goalML: Int) -> Int {
        let target = (goalML * SipConfig.streakThresholdPercent.value + 99) / 100
        let missing = max(0, target - countedML)
        guard missing > 0 else { return 0 }
        return SipConfig.quickAddSizes.value.first { $0 >= missing } ?? missing
    }
}

public enum PaceStatus: Sendable, Equatable {
    case hidden, onPace, ahead(Int), behind(Int)

    public var label: String? { label(in: .ml) }

    public func label(in unit: VolumeUnit) -> String? {
        switch self {
        case .hidden: nil
        case .onPace: "On pace"
        case .ahead(let ml): "Ahead by \(Units.amount(ml, unit))"
        case .behind(let ml): "\(Units.amount(ml, unit)) to catch up"
        }
    }
}

/// The pace pill on Today (section 8.15).
public enum PaceLine {
    public static func status(minuteOfDay: Int, countedML: Int, goalML: Int, wakeMinutes: Int, bedtimeMinutes: Int) -> PaceStatus {
        if countedML >= goalML || minuteOfDay >= bedtimeMinutes { return .hidden }
        let span = max(1, bedtimeMinutes - wakeMinutes)
        let share = min(max(Double(minuteOfDay - wakeMinutes) / Double(span), 0), 1)
        let expected = Double(goalML) * share
        let delta = Int(((Double(countedML) - expected) / 10).rounded(.toNearestOrAwayFromZero)) * 10
        if delta >= 10 { return .ahead(delta) }
        if delta <= -10 { return .behind(-delta) }
        return .onPace
    }
}

/// A planned nudge (section 8.6).
public struct PlannedNudge: Sendable, Equatable {
    public let minuteOfDay: Int
    public let suggestedML: Int
    public let reason: String
    public let held: Bool

    public init(minuteOfDay: Int, suggestedML: Int, reason: String = "", held: Bool = false) {
        self.minuteOfDay = minuteOfDay
        self.suggestedML = suggestedML
        self.reason = reason
        self.held = held
    }
}

/// Pre-run top-up (section 8.6, C-21): one object explains every pre-run number.
public struct PreRunPlan: Sendable, Equatable {
    public static let targetML = Constant(500, .sample)
    public static let windowMinutes = Constant(40, .sample)

    public let runAt: Date
    public let drunkML: Int
    public var targetML: Int { Self.targetML.value }
    public var remainingML: Int { max(0, targetML - drunkML) }

    public init(runAt: Date, now: Date, entries: [DrinkEntry]) {
        self.runAt = runAt
        let start = runAt.addingTimeInterval(-Double(Self.windowMinutes.value) * 60)
        drunkML = entries.filter { $0.loggedAt >= start && $0.loggedAt <= min(now, runAt) }
            .reduce(0) { $0 + $1.countedML }
    }
}

public enum ReminderPlanner {
    /// Evenly spaced slots from 10 minutes after wake, or the end of the quiet hours if later, to one hour before quiet hours,
    /// at most min(style target, `maxPerDay`), never closer than `minGapMinutes`, rounded to 5 minutes.
    public static func slots(_ settings: ReminderSettings) -> [Int] {
        let first = max(settings.wakeMinutes + 10, settings.quietUntilMinutes)
        let last = settings.quietFromMinutes - 60
        let count = max(1, min(settings.style.targetCount, settings.maxPerDay))
        guard last > first, count > 1 else { return [first] }
        let spacing = max(settings.minGapMinutes, ((last - first) / (count - 1)) / 5 * 5)
        return stride(from: first, through: last, by: spacing).prefix(count).map { $0 }
    }

    /// The day's plan with reasons. Busy intervals hold a nudge until they end ("Held quietly").
    /// A run adds a top-up 30 minutes before and a recovery nudge after; the last slot is "Last sip".
    public static func plan(_ settings: ReminderSettings, goalML: Int, busy: [ClosedRange<Int>] = [],
                            runAtMinute: Int? = nil) -> [PlannedNudge] {
        var base = slots(settings)
        if let run = runAtMinute {
            base.removeAll { abs($0 - (run - 30)) < settings.minGapMinutes || abs($0 - (run + 60)) < settings.minGapMinutes }
        }
        let per = min(max(GoalEngine.round50(goalML / max(1, base.count)), 150), 500)
        var result: [PlannedNudge] = []
        for (index, slot) in base.enumerated() {
            var minute = slot, held = false, reason = index == 0 ? "Wake-up glass" : "Steady sip"
            if index == base.count - 1 { reason = "Last sip" }
            if let meeting = busy.first(where: { $0.contains(slot) }) {
                minute = meeting.upperBound
                held = true
                reason = "Held quietly, \(meeting.upperBound - meeting.lowerBound) min meeting"
            }
            result.append(PlannedNudge(minuteOfDay: minute, suggestedML: index == 0 ? SipConfig.wakeUpGlassML.value : per,
                                       reason: reason, held: held))
        }
        if let run = runAtMinute {
            result += [PlannedNudge(minuteOfDay: run - 30, suggestedML: PreRunPlan.targetML.value, reason: "Before your run"),
                       PlannedNudge(minuteOfDay: run + 60, suggestedML: 500, reason: "Recovery")]
                .filter { $0.minuteOfDay >= settings.quietUntilMinutes && $0.minuteOfDay < settings.quietFromMinutes }
        }
        result.sort { $0.minuteOfDay < $1.minuteOfDay }
        // Keep the minimum gap after holds and run slots move things around.
        var spaced: [PlannedNudge] = []
        for nudge in result where spaced.last.map({ nudge.minuteOfDay - $0.minuteOfDay >= settings.minGapMinutes }) ?? true {
            spaced.append(nudge)
        }
        return Array(spaced.prefix(settings.maxPerDay))
    }

    /// The next slot after `minuteOfDay`, with an amount that spreads what is left over the rest of the day.
    public static func next(after minuteOfDay: Int, settings: ReminderSettings, countedML: Int, goalML: Int) -> PlannedNudge? {
        guard countedML < goalML else { return nil }
        let remaining = slots(settings).filter { $0 > minuteOfDay }
        guard let slot = remaining.first else { return nil }
        let share = (goalML - countedML) / remaining.count
        let suggested = min(max(GoalEngine.round50(share), 150), 500)
        return PlannedNudge(minuteOfDay: slot, suggestedML: suggested)
    }

    /// "Only when I am behind": a nudge is due only when counted is under the pace line at that minute.
    public static func isBehind(minuteOfDay: Int, countedML: Int, goalML: Int, settings: ReminderSettings) -> Bool {
        if case .behind = PaceLine.status(minuteOfDay: minuteOfDay, countedML: countedML, goalML: goalML,
                                          wakeMinutes: settings.wakeMinutes, bedtimeMinutes: settings.bedtimeMinutes) { return true }
        return false
    }

    /// The nudges of `plan` to send if nothing more is logged. Those around a run follow the run, not the pace.
    public static func due(_ plan: [PlannedNudge], countedML: Int, goalML: Int, settings: ReminderSettings) -> [PlannedNudge] {
        guard settings.onlyWhenBehind else { return plan }
        return plan.filter {
            $0.reason == "Before your run" || $0.reason == "Recovery"
                || isBehind(minuteOfDay: $0.minuteOfDay, countedML: countedML, goalML: goalML, settings: settings)
        }
    }
}
