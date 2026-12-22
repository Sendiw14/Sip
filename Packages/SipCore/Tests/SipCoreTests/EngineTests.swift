import Foundation
import Testing
@testable import SipCore

@Suite struct GoalEngineTests {
    let base = GoalInput(weightKg: 63, activity: .active, climate: .warm)

    @Test(arguments: [
        (nil, 2_500), (28.0, 2_500), (30.0, 2_700), (31.0, 2_800), (34.0, 2_900), (40.0, 2_900),
    ] as [(Double?, Int)])
    func hotDayVectors(maxC: Double?, expected: Int) {
        var input = base
        input.forecastMaxC = maxC
        #expect(GoalEngine.goal(input).goalML == expected)
    }

    @Test func hotDayOffIgnoresForecast() {
        var input = base
        input.forecastMaxC = 31
        input.hotDayExtraOn = false
        #expect(GoalEngine.goal(input).goalML == 2_500)
    }

    @Test func otherVectors() {
        #expect(GoalEngine.goal(GoalInput(weightKg: 63, activity: .light, climate: .mild)).goalML == 2_200)
        #expect(GoalEngine.goal(GoalInput(weightKg: 63, activity: .athlete, climate: .hot, forecastMaxC: 34)).goalML == 3_300)
        #expect(GoalEngine.goal(GoalInput(weightKg: 30, activity: .light, climate: .mild)).goalML == 1_200)
        #expect(GoalEngine.goal(GoalInput(weightKg: 90, activity: .athlete, climate: .hot, doctorLimitML: 2_000)).goalML == 2_000)
    }

    /// The app prints this as "Hot day +400 ml", so it must be what the heat added, not what the forecast asked for.
    @Test func hotDayExtraIsWhatTheGoalReallyGained() {
        let hot = GoalEngine.goal(GoalInput(weightKg: 63, activity: .active, climate: .warm, forecastMaxC: 33))
        #expect(hot.hotDayML == hot.goalML - 2_500)
        let body = SipConfig.bodyMLPerKg.value
        let kg = Double(SipConfig.goalCeilingML.value - 100 - Activity.light.adderML - Climate.mild.adderML) / Double(body)
        let capped = GoalEngine.goal(GoalInput(weightKg: kg, activity: .light, climate: .mild, forecastMaxC: 40))
        #expect(capped.goalML == SipConfig.goalCeilingML.value)
        #expect(capped.hotDayML == 100)
        #expect(GoalEngine.goal(GoalInput(weightKg: 200, activity: .athlete, climate: .hot, forecastMaxC: 40)).hotDayML == 0)
    }

    @Test func breakdownStartsWithBody() {
        let lines = GoalEngine.goal(base).lines
        #expect(lines.first?.hasPrefix("Body, 63 kg x 35 ml") == true)
        #expect(lines.last?.contains("a day, rounded") == true)
    }

    @Test func linesSpeakThePersonsUnit() {
        let result = GoalEngine.goal(base, unit: .oz)
        #expect(result.goalML == GoalEngine.goal(base).goalML)
        #expect(result.lines.first == "Body, 63 kg x 35 ml = 75 oz")
        #expect(result.lines.last == "85 oz a day, rounded")
        #expect(result.lines.dropFirst().allSatisfy { !$0.contains(" ml") })
    }

    @Test func monotonicInWeight() {
        var last = 0
        for kg in stride(from: 30.0, through: 200, by: 0.5) {
            let goal = GoalEngine.goal(GoalInput(weightKg: kg, activity: .active, climate: .warm)).goalML
            #expect(goal >= last)
            last = goal
        }
    }
}

@Suite struct CatalogTests {
    @Test func vectors() {
        #expect(HydrationCatalog.counted(volumeML: 250, kind: .coffee) == 200)
        #expect(HydrationCatalog.counted(volumeML: 180, kind: .coffee) == 144)
        #expect(HydrationCatalog.counted(volumeML: 330, factorPercent: 90) == 297)
        #expect(HydrationCatalog.counted(volumeML: 350, kind: .coconutWater) == 350)
        #expect(HydrationCatalog.counted(volumeML: 500, kind: .alcohol) == 0)
    }

    @Test func countedNeverExceedsVolume() {
        for volume in stride(from: 0, through: 2_000, by: 7) {
            for kind in DrinkKind.allCases {
                let c = HydrationCatalog.counted(volumeML: volume, kind: kind)
                #expect(c >= 0 && c <= volume)
            }
        }
    }
}

@Suite struct DayKeyTests {
    func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
    let colombo = TimeZone(identifier: "Asia/Colombo")!

    @Test func dayStartBoundary() {
        #expect(DayBucketing.dayKey(for: date("2026-12-13T22:00:00Z"), timeZone: colombo, dayStartMinutes: 240) == "2026-12-13") // 03:30 local
        #expect(DayBucketing.dayKey(for: date("2026-12-13T22:30:00Z"), timeZone: colombo, dayStartMinutes: 240) == "2026-12-14") // 04:00 local
    }

    @Test(arguments: [
        ("America/New_York", "2026-03-08T09:00:00Z", "2026-03-08"), // 05:00 EDT after spring forward
        ("America/New_York", "2026-11-01T08:30:00Z", "2026-10-31"), // 03:30 EST before day start
        ("Europe/London", "2026-03-29T03:30:00Z", "2026-03-29"),   // 04:30 BST
        ("Europe/London", "2026-10-25T04:00:00Z", "2026-10-25"),   // 04:00 GMT
        ("Pacific/Kiritimati", "2026-12-13T14:30:00Z", "2026-12-14"), // +14, 04:30 local
    ])
    func dstAndFarZones(zone: String, iso: String, expected: String) {
        #expect(DayBucketing.dayKey(for: date(iso), timeZone: TimeZone(identifier: zone)!, dayStartMinutes: 240) == expected)
    }

    @Test func keyArithmetic() {
        #expect(DayBucketing.key("2026-12-31", addingDays: 1) == "2027-01-01")
        #expect(DayBucketing.days(from: "2026-12-01", to: "2026-12-13") == 12)
        #expect(DayBucketing.weekday(of: "2026-12-13") == 1) // Sunday
    }
}

@Suite struct StreakTests {
    func days(_ percents: [Int], frozen: Set<Int> = []) -> [DayStatus] {
        percents.enumerated().map { i, p in
            DayStatus(dayKey: "d\(i)", countedML: p * 25, goalML: 2_500, frozen: frozen.contains(i))
        }
    }

    @Test func vectors() {
        #expect(StreakEngine.currentStreak(days([90, 85, 79, 100])) == 1)
        #expect(StreakEngine.currentStreak(days([90, 85, 100])) == 3)
        #expect(StreakEngine.currentStreak(days([90, 85, 79, 100], frozen: [2])) == 3)
        #expect(StreakEngine.currentStreak(days([90, 85, 40])) == 2) // unfinished today never breaks it
    }

    @Test func neededForStreak() {
        #expect(StreakEngine.neededForStreak(countedML: 1_775, goalML: 2_500) == 250) // 71% needs 225
    }

    @Test func streakNeverExceedsDays() {
        let list = days([100, 100, 100])
        #expect(StreakEngine.currentStreak(list) <= list.count)
    }
}

@Suite struct PaceTests {
    @Test func figmaDay() {
        // 16:10, 1,450 of 2,500, wake 07:00, bed 23:00: expected 1,432, ahead by 20.
        #expect(PaceLine.status(minuteOfDay: 970, countedML: 1_450, goalML: 2_500, wakeMinutes: 420, bedtimeMinutes: 1_380) == .ahead(20))
    }

    @Test func edges() {
        #expect(PaceLine.status(minuteOfDay: 300, countedML: 0, goalML: 2_500, wakeMinutes: 420, bedtimeMinutes: 1_380) == .onPace)
        #expect(PaceLine.status(minuteOfDay: 1_380, countedML: 100, goalML: 2_500, wakeMinutes: 420, bedtimeMinutes: 1_380) == .hidden)
        #expect(PaceLine.status(minuteOfDay: 900, countedML: 2_600, goalML: 2_500, wakeMinutes: 420, bedtimeMinutes: 1_380) == .hidden)
        #expect(PaceLine.status(minuteOfDay: 900, countedML: 500, goalML: 2_500, wakeMinutes: 420, bedtimeMinutes: 1_380) == .behind(750))
    }
}

@Suite struct PlannerTests {
    @Test func slotsRespectLimits() {
        let s = ReminderSettings()
        let slots = ReminderPlanner.slots(s)
        #expect(slots.first == 430) // 07:10 wake-up glass
        #expect(slots.count <= s.maxPerDay)
        #expect(zip(slots, slots.dropFirst()).allSatisfy { $1 - $0 >= s.minGapMinutes })
        #expect(slots.allSatisfy { $0 < s.quietFromMinutes })
    }

    @Test func noNudgeAfterGoal() {
        #expect(ReminderPlanner.next(after: 600, settings: ReminderSettings(), countedML: 2_500, goalML: 2_500) == nil)
    }
}

@Suite struct ReefTests {
    @Test func levelsAndCorals() {
        let s = ReefEngine.state(ReefProgress(hasAnyEntry: true, earliestHourEver: 7, goalDays: 14, bestGoalStreak: 2))
        #expect(s.levelName == "Lagoon")
        #expect(s.corals == 3)
        #expect(s.foundIDs.contains("blueTang"))
        #expect(s.foundIDs.contains("clownFish"))
        #expect(!s.foundIDs.contains("lanternFish"))
        #expect(s.nextVisitor?.species.id == "lanternFish")
    }

    @Test func firstDayWaitsForQuarter() {
        let e = DrinkEntry(kind: .water, volumeML: 250, loggedAt: Date(), timeZone: .gmt, dayStartMinutes: 240)
        #expect(ReefEngine.fishToday([e], goalML: 2_500, isFirstDay: true) == 0)
        #expect(ReefEngine.fishToday([e, e, e], goalML: 2_500, isFirstDay: true) == 3)
        #expect(ReefEngine.fishToday([e], goalML: 2_500, isFirstDay: false) == 1)
    }
}

@Suite struct InsightsTests {
    @Test func goalDaysMatchBars() {
        let litres = [2.6, 2.4, 1.6, 2.5, 2.7, 1.1, 2.3]
        let history = litres.enumerated().map { i, l in
            DayStatus(dayKey: DayBucketing.key("2026-12-07", addingDays: i), countedML: Int(l * 1_000), goalML: 2_500)
        }
        let s = InsightsEngine.summary(history, endingAt: "2026-12-13", length: 7, goalML: 2_500,
                                       firstKey: "2026-12-07", todayKey: "2026-12-13")
        #expect(s.goalDays == 3)
        #expect(s.days.filter { $0.countedML >= 2_500 }.count == s.goalDays)
    }
}

@Suite struct DipTests {
    @Test func onlyFullBucketsAndNeedsData() {
        let tz = TimeZone.gmt
        func e(_ h: Int, _ ml: Int) -> DrinkEntry {
            DrinkEntry(kind: .water, volumeML: ml, loggedAt: Date(timeIntervalSince1970: Double(h * 3_600)), timeZone: tz, dayStartMinutes: 0)
        }
        let entries = [e(8, 500), e(11, 500), e(17, 500), e(20, 500)] // nothing 13 to 16
        #expect(InsightsEngine.dip(entries, daysOfData: 3) == nil)
        let dip = InsightsEngine.dip(entries, daysOfData: 7, wakeHour: 7, bedHour: 22)
        #expect(dip?.startHour == 13 && dip?.endHour == 16)
    }
}
