import Foundation
import Testing
@testable import SipCore

private let utc = TimeZone(identifier: "UTC")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso + "Z")! }
private func entry(_ iso: String, _ ml: Int, _ kind: DrinkKind = .water) -> DrinkEntry {
    DrinkEntry(kind: kind, volumeML: ml, loggedAt: at(iso), timeZone: utc, dayStartMinutes: 240)
}

@Suite struct SafetyTests {
    @Test func specVectors() {
        let trip = [entry("2026-12-13T12:00:00", 1_500), entry("2026-12-13T12:40:00", 1_500), entry("2026-12-13T13:30:00", 1_200)]
        #expect(SafetyLimiter.trips(trip))
        let ok = [entry("2026-12-13T12:00:00", 1_500), entry("2026-12-13T12:40:00", 1_500), entry("2026-12-13T13:30:00", 900)]
        #expect(!SafetyLimiter.trips(ok))
        let spread = [entry("2026-12-13T08:00:00", 2_000), entry("2026-12-13T11:30:00", 2_100)]
        #expect(!SafetyLimiter.trips(spread))
    }

    @Test func doctorLimit() {
        #expect(SafetyLimiter.trips([], doctorLimitML: 2_000, countedToday: 2_250))
        #expect(!SafetyLimiter.trips([], doctorLimitML: 2_000, countedToday: 2_200))
    }
}

@Suite struct FreezeTests {
    // 2026-12-07 is a Monday.
    func days(_ percents: [Int], from start: String = "2026-12-07") -> [DayStatus] {
        percents.enumerated().map { DayStatus(dayKey: DayBucketing.key(start, addingDays: $0.offset), countedML: $0.element * 25, goalML: 2_500) }
    }

    @Test func specVector() {
        let list = days([90, 85, 79, 100])
        let result = FreezeEngine.apply(list, manual: [], auto: true)
        #expect(result.frozenKeys == ["2026-12-09"])
        #expect(result.freezesLeft == 0)
        let applied = list.map { DayStatus(dayKey: $0.dayKey, countedML: $0.countedML, goalML: $0.goalML, frozen: result.frozenKeys.contains($0.dayKey)) }
        #expect(StreakEngine.currentStreak(applied) == 3)
    }

    @Test func noAutoNoFreeze() {
        let result = FreezeEngine.apply(days([90, 85, 79, 100]), manual: [], auto: false)
        #expect(result.frozenKeys.isEmpty)
        #expect(result.freezesLeft == 1)
    }

    @Test func atMostOneBanked() {
        // Two Mondays pass with no use: still one freeze, so the second light day breaks.
        let result = FreezeEngine.apply(days(Array(repeating: 90, count: 10) + [50, 50, 90], from: "2026-11-30"), manual: [], auto: true)
        #expect(result.frozenKeys.count == 1)
    }
}

@Suite struct PlannerSpecTests {
    @Test func firstNudgeAndMeetingHold() {
        var settings = ReminderSettings()
        settings.enabled = true
        let plan = ReminderPlanner.plan(settings, goalML: 2_500, busy: [660...705])
        #expect(plan.first?.minuteOfDay == 430)
        #expect(plan.first?.suggestedML == 300)
        #expect(plan.count <= settings.maxPerDay)
        for (a, b) in zip(plan, plan.dropFirst()) { #expect(b.minuteOfDay - a.minuteOfDay >= 60) }
        let slots = ReminderPlanner.slots(settings)
        if slots.contains(where: { (660...705).contains($0) }) {
            #expect(plan.contains { $0.held && $0.minuteOfDay == 705 })
        }
    }

    @Test func styleCounts() {
        var settings = ReminderSettings()
        settings.style = .gentle
        #expect(ReminderPlanner.slots(settings).count == 4)
        settings.style = .nudgy
        #expect(ReminderPlanner.slots(settings).count == 6) // capped by maxPerDay
    }

    @Test func quietUntilHoldsTheFirstNudge() {
        var settings = ReminderSettings()
        settings.quietUntilMinutes = 9 * 60
        #expect(ReminderPlanner.slots(settings).first == 9 * 60)
        settings.quietUntilMinutes = 5 * 60
        #expect(ReminderPlanner.slots(settings).first == settings.wakeMinutes + 10)
    }

    @Test func lateRunStaysOutOfQuietHours() {
        let settings = ReminderSettings()
        let plan = ReminderPlanner.plan(settings, goalML: 2_500, runAtMinute: settings.quietFromMinutes - 20)
        #expect(plan.contains { $0.reason == "Before your run" })
        #expect(!plan.contains { $0.reason == "Recovery" })
    }

    @Test func onlyWhenBehind() {
        var settings = ReminderSettings()
        let plan = ReminderPlanner.plan(settings, goalML: 2_500, runAtMinute: 17 * 60)
        #expect(ReminderPlanner.due(plan, countedML: 2_400, goalML: 2_500, settings: settings) == plan)
        settings.onlyWhenBehind = true
        // Nearly done: only the run's own nudges stay. Nothing logged: every nudge after waking is due.
        let ahead = ReminderPlanner.due(plan, countedML: 2_400, goalML: 2_500, settings: settings)
        #expect(ahead.contains { $0.reason == "Before your run" })
        #expect(!ahead.contains { $0.minuteOfDay < 16 * 60 })
        #expect(ReminderPlanner.due(plan, countedML: 0, goalML: 2_500, settings: settings) == plan)
    }

    @Test func preRunPlan() {
        let run = at("2026-12-13T17:00:00")
        let plan = PreRunPlan(runAt: run, now: at("2026-12-13T16:40:00"),
                              entries: [entry("2026-12-13T16:30:00", 200), entry("2026-12-13T15:00:00", 300)])
        #expect(plan.drunkML == 200)
        #expect(plan.remainingML == 300)
    }
}

@Suite struct ForecastTests {
    @Test func specVector() {
        let input = GoalInput(weightKg: 63, activity: .active, climate: .warm)
        let f = ForecastEngine.forecast(input: input, weather: .curve(max: 31))
        #expect(f.goalML == 2_800)
        #expect(f.deltaML == 300)
        #expect(f.rows.compactMap(\.deltaML) == [300])
        #expect(f.hourlyML.reduce(0) { $0 + $1.ml } == 2_800)
        #expect(f.peakHour == 15)
    }

    @Test func coolDayNoDelta() {
        let f = ForecastEngine.forecast(input: GoalInput(weightKg: 63, activity: .active, climate: .warm), weather: .curve(max: 24))
        #expect(f.deltaML == 0)
        #expect(f.rows.compactMap(\.deltaML).isEmpty)
    }

    @Test func heatOffAddsNothing() {
        let input = GoalInput(weightKg: 63, activity: .active, climate: .warm, hotDayExtraOn: false)
        let f = ForecastEngine.forecast(input: input, weather: .curve(max: 34))
        #expect(f.goalML == 2_500)
        #expect(f.deltaML == 0)
        #expect(f.rows.isEmpty)
    }

    @Test func rowsUseTheUnitAndTheCoffeeFactor() {
        let f = ForecastEngine.forecast(input: GoalInput(weightKg: 63, activity: .active, climate: .warm), weather: .curve(max: 24),
                                        coffeesToday: 2, coffeePercent: 65, runAt: at("2026-12-13T17:00:00"), unit: .oz)
        #expect(f.rows.map(\.detail) == ["Top up 17 oz before", "Counted at 65%"])
    }
}

@Suite struct RunAndEnergyTests {
    @Test func sweat() {
        #expect(RunEstimator.sweatRateMLPerHour(tempC: 31, humid: true) == 1_140)
        #expect(RunEstimator.sweatRateMLPerHour(tempC: 10, humid: false) == 600)
        #expect(RunEstimator.sweatRateMLPerHour(tempC: 60, humid: true) == 1_500)
        #expect(RunEstimator.recoveryML(lossML: 600) == 700)
        #expect(RunEstimator.marksCrossed(from: 4_900, to: 5_100) == 1)
    }

    @Test func energyNeedsData() {
        let few = (0..<10).map { EnergyCheckIn(dayKey: "d\($0)", level: 5, countedBy2PM: 2_000) }
        #expect(EnergyEngine.noticed(few) == nil)
        let high = (0..<7).map { EnergyCheckIn(dayKey: "h\($0)", level: 4, countedBy2PM: 1_600) }
        let low = (0..<7).map { EnergyCheckIn(dayKey: "l\($0)", level: 3, countedBy2PM: 900) }
        #expect(EnergyEngine.noticed(high + low)?.contains("higher") == true)
        let flat = (0..<7).map { EnergyCheckIn(dayKey: "f\($0)", level: 3, countedBy2PM: 1_600) }
        #expect(EnergyEngine.noticed(flat + low) == nil)
    }
}

@Suite struct SocialTests {
    @Test func snapshotSharesOnlyAllowedFields() {
        let snapshot = DaySnapshot(displayName: "Maya", dayKey: "2026-12-13", percent: 71, streak: 9, updatedAt: .now)
        let fields = Set(Mirror(reflecting: snapshot).children.compactMap(\.label))
        #expect(fields == ["displayName", "dayKey", "percent", "streak", "updatedAt"])
    }

    @Test func pearlsAndSharedStreak() {
        let mine = ["2026-12-11": 100, "2026-12-12": 110, "2026-12-13": 60]
        let theirs = ["2026-12-11": 105, "2026-12-12": 90, "2026-12-13": 90]
        #expect(PearlEngine.pearlDays(mine: mine, theirs: theirs) == ["2026-12-11"])
        #expect(PearlEngine.sharedStreak(mine: mine, theirs: theirs, todayKey: "2026-12-13") == 2)
    }

    @Test func pairingPhraseIsStable() {
        let a = PairingPhrase.phrase(shareID: "share-1", inviter: "Sam")
        #expect(a == PairingPhrase.phrase(shareID: "share-1", inviter: "Sam"))
        #expect(a != PairingPhrase.phrase(shareID: "share-2", inviter: "Sam"))
        #expect(a.split(separator: " ").count == 2)
    }

    @Test func weekStartsMonday() {
        #expect(ChallengeEngine.weekStart("2026-12-13") == "2026-12-07") // Sunday
        #expect(ChallengeEngine.weekStart("2026-12-07") == "2026-12-07") // Monday
    }

    @Test func earlyBird() {
        let week = [entry("2026-12-07T07:30:00", 250), entry("2026-12-08T07:10:00", 250), entry("2026-12-09T09:00:00", 250)]
        let challenge = ChallengeEngine.all.first { $0.id == "earlyBird" }!
        #expect(ChallengeEngine.progress(challenge, week: week, goalML: 2_500) == 2)
    }

    @Test func splashLimit() {
        #expect(SplashLimit.canSend(sentToday: 2))
        #expect(!SplashLimit.canSend(sentToday: 3))
    }
}

@Suite struct ExportAndUnitsTests {
    @Test func csvNeutralisesFormulas() {
        #expect(CSVExport.escape("=SUM(A1)") == "'=SUM(A1)")
        #expect(CSVExport.escape("+1") == "'+1")
        #expect(CSVExport.escape("@x") == "'@x")
        #expect(CSVExport.escape("a,b") == "\"a,b\"")
        #expect(CSVExport.escape("plain") == "plain")
        let csv = CSVExport.entries([entry("2026-12-13T10:00:00", 300)])
        #expect(csv.split(separator: "\n").count == 2)
    }

    @Test func units() {
        #expect(Units.amount(1_450, .ml) == "1,450 ml")
        #expect(Units.amount(1_450, .oz) == "49 oz")
        #expect(Units.amount(237, .cups) == "1.0 cups")
        #expect(Units.long(2_400, .ml) == "2.4 L")
        #expect(Units.toML(1, .cups) == 237)
    }

    @Test func yearTotalFollowsTheUnit() {
        #expect(Units.yearTotal(69_000, .ml) == ("69", "litres"))
        #expect(Units.yearTotal(4_200, .ml) == ("4.2", "L"))
        #expect(Units.yearTotal(69_000, .oz) == ("2,333", "oz"))
        #expect(Units.yearTotal(69_000, .cups) == ("291.1", "cups"))
    }

    @Test func mixGroups() {
        let mix = InsightsEngine.mix([entry("2026-12-13T08:00:00", 250), entry("2026-12-13T09:00:00", 180, .coffee)])
        #expect(mix.first?.group == "Water")
        #expect(mix.first(where: { $0.group == "Tea and coffee" })?.ml == 144)
    }

    @Test func plusGating() {
        #expect(Entitlements.allows(.logging, hasPlus: false))
        #expect(!Entitlements.allows(.thirstForecast, hasPlus: false))
        #expect(Entitlements.themeAllowed(.coral, hasPlus: false))
        #expect(!Entitlements.themeAllowed(.night, hasPlus: false))
        #expect(Entitlements.circleLimit(hasPlus: true) == 5)
    }

    @Test func healthTypesAreOnlyWhatSipUses() {
        #expect(PrivacyInventory.healthTypes().map(\.name) == ["Water", "Body weight"])
        let health = PrivacyInventory.facts(iCloudSync: false, shareWithDuo: false).first { $0.title == "Apple Health" }
        #expect(health?.detail == "Writes water. Reads body weight to set your goal. Never heart rate.")
    }

    @Test func profileDecodesOldJSON() throws {
        let old = #"{"displayName":"Sam","weightKg":70,"onboardingDone":true}"#.data(using: .utf8)!
        let profile = try JSONDecoder().decode(Profile.self, from: old)
        #expect(profile.displayName == "Sam")
        #expect(profile.weightKg == 70)
        #expect(profile.autoFreeze)
        #expect(profile.presets.count == DrinkKind.allCases.count)
    }
}

@Suite struct ReefAwardTests {
    @Test func awardedSpeciesAreFoundOnce() {
        let p = ReefProgress(hasAnyEntry: true, earliestHourEver: 10, goalDays: 0, bestGoalStreak: 0, awardedIDs: ["mintWrasse", "mintWrasse"])
        #expect(ReefEngine.state(p).foundIDs.contains("mintWrasse"))
    }
}
