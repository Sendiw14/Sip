import SipCore
import SwiftData
import XCTest
@testable import Sip

/// A drink can reach the phone twice (live message and queued transfer); it must count once.
@MainActor
final class WatchLinkTests: XCTestCase {
    func testSameDrinkMergesOnce() throws {
        let container = try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let entry = DrinkEntry(kind: .water, volumeML: 500, loggedAt: .now, timeZone: .current, dayStartMinutes: 0, source: .watch)

        XCTAssertTrue(WatchLink.merge(entry, in: context))
        XCTAssertFalse(WatchLink.merge(entry, in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DrinkEntryRecord>()), 1)
    }

    /// Undo on the Watch must win whichever way round the drink and its removal arrive.
    func testUndoRemovesTheDrinkInAnyOrder() throws {
        for removalFirst in [false, true] {
            let container = try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            let context = container.mainContext
            let entry = DrinkEntry(kind: .water, volumeML: 500, loggedAt: .now, timeZone: .current, dayStartMinutes: 0, source: .watch)

            for deleted in removalFirst ? [true, false, true] : [false, true, false] {
                WatchLink.merge(entry, deleted: deleted, in: context)
            }
            let records = try context.fetch(FetchDescriptor<DrinkEntryRecord>())
            XCTAssertEqual(records.count, 1)
            XCTAssertNotNil(records.first?.deletedAt)
        }
        let entry = DrinkEntry(kind: .water, volumeML: 250, loggedAt: .now, timeZone: .current, dayStartMinutes: 0)
        XCTAssertEqual(WatchLink.Transfer(WatchLink.encode(entry, deleted: true))?.deleted, true)
        XCTAssertEqual(WatchLink.Transfer(WatchLink.encode(entry))?.deleted, false)
    }

    /// 77 asks only about drinks this iPhone has never seen: not one it has, one removed here, or an old one.
    func testOnlyUnknownWatchDrinksAreAskedAbout() throws {
        let container = try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        func drink(_ daysAgo: Double = 0) -> DrinkEntry {
            DrinkEntry(kind: .water, volumeML: 250, loggedAt: .now.addingTimeInterval(-daysAgo * 86_400), timeZone: .current, dayStartMinutes: 0)
        }
        let known = drink(), removed = drink(), lost = drink(), old = drink(3)
        WatchLink.merge(known, in: context)
        WatchLink.merge(removed, deleted: true, in: context)
        let list = [known, removed, lost, old].compactMap { WatchLink.Transfer(WatchLink.encode($0)) }
        XCTAssertEqual(WatchLink.unknown(list, in: context).map(\.id), [lost.id])
    }

    func testTransferRejectsBadPayloads() {
        let good = WatchLink.encode(DrinkEntry(kind: .water, volumeML: 250, loggedAt: .now, timeZone: .current, dayStartMinutes: 0))
        XCTAssertNotNil(WatchLink.Transfer(good))
        var tooBig = good; tooBig["volumeML"] = 5_000
        XCTAssertNil(WatchLink.Transfer(tooBig))
        var badKind = good; badKind["kind"] = "lava"
        XCTAssertNil(WatchLink.Transfer(badKind))
        var badFactor = good; badFactor["factor"] = 900
        XCTAssertEqual(WatchLink.Transfer(badFactor)?.factor, 100)
    }

    /// The Watch shows the phone's goal unchanged, even a doctor's below the custom-goal floor, and uses its unit and day start.
    func testPhoneSettingsReachTheWatch() throws {
        let sent = PhoneToday(goalML: 800, countedML: 600, dayKey: "2026-03-10", unit: .oz, dayStartMinutes: 0)
        XCTAssertEqual(PhoneToday(sent.payload), sent)

        let container = try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let zone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let twoAM = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-03-10T02:00:00Z"))
        // At the default 4 AM start this drink belongs to the 9th; at the phone's midnight start, to the 10th.
        LedgerService.log(.water, volumeML: 250, source: .watch, in: context, now: twoAM, timeZone: zone)
        LedgerService.adopt(sent, in: context)
        XCTAssertEqual(LedgerService.entries(in: context).map(\.dayKey), ["2026-03-10"])

        let today = LedgerService.snapshot(in: context, now: twoAM, timeZone: zone, phone: sent)
        XCTAssertEqual([today.goalML, today.countedML], [800, 600])
        XCTAssertEqual(today.unit, .oz)
        // A new day keeps the last goal and drops the phone's old total.
        let tomorrow = LedgerService.snapshot(in: context, now: twoAM.addingTimeInterval(86_400), timeZone: zone, phone: sent)
        XCTAssertEqual([tomorrow.goalML, tomorrow.countedML], [800, 0])
    }

    /// Away from the phone the Watch counts its own drinks on top of the phone's last total, and a relaunch keeps them.
    func testWatchDrinksCountAwayFromThePhone() {
        let before = PhoneToday.stored
        defer { PhoneToday.stored = before }
        let sent = PhoneToday(goalML: 2_500, countedML: 1_450, dayKey: "2026-03-10", sentAt: 1_000)
        PhoneToday.stored = nil
        PhoneToday.receive(sent)
        PhoneToday.count(250, on: "2026-03-10")
        PhoneToday.receive(sent)
        XCTAssertEqual(PhoneToday.stored?.countedML, 1_700, "the same message again, as at every launch")
        PhoneToday.count(-250, on: "2026-03-10")
        PhoneToday.count(250, on: "2026-03-11")
        XCTAssertEqual(PhoneToday.stored?.countedML, 1_450, "undone, and another day's drink is not today's")
        PhoneToday.receive(PhoneToday(goalML: 2_500, countedML: 1_600, dayKey: "2026-03-10", sentAt: 2_000))
        XCTAssertEqual(PhoneToday.stored?.countedML, 1_600)
    }

    func testPhoneSettingsFromAnOldPhoneOrBadValues() throws {
        let old: [String: Any] = ["goalML": 2_500, "countedML": 0, "dayKey": "2026-03-10"]
        let today = try XCTUnwrap(PhoneToday(old))
        XCTAssertNil(today.unit)
        XCTAssertNil(today.dayStartMinutes)

        var badSettings = old; badSettings["unit"] = "barrels"; badSettings["dayStartMinutes"] = 5_000
        XCTAssertEqual(PhoneToday(badSettings), today)
        var badGoal = old; badGoal["goalML"] = 0
        XCTAssertNil(PhoneToday(badGoal))
        var badTotal = old; badTotal["countedML"] = -1
        XCTAssertNil(PhoneToday(badTotal))
        XCTAssertNil(PhoneToday([:]))
    }

    /// Widgets, Siri and the Live Activity follow the app: no next sip on a paused day.
    func testSnapshotHasNoNextSipWhilePaused() throws {
        let container = try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let zone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let noon = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-03-10T12:00:00Z"))
        XCTAssertNotNil(LedgerService.snapshot(in: context, now: noon, timeZone: zone).nextNudge)
        LedgerService.setPaused(true, in: context, now: noon, timeZone: zone)
        XCTAssertNil(LedgerService.snapshot(in: context, now: noon, timeZone: zone).nextNudge)
    }

    /// The hot-day extra needs today's forecast, weather on and "Adapt to heat" on; a cache without a day is ignored.
    func testSnapshotGoalFollowsTodaysHeat() throws {
        let key = SharedStore.Keys.weatherCache
        let before = SharedStore.defaults.data(forKey: key)
        defer { SharedStore.defaults.set(before, forKey: key) }
        var profile = Profile()
        profile.weatherOn = true
        let hot = WeatherSnapshot(maxTempC: 31)
        func goal(_ profile: Profile) -> Int { GoalEngine.goal(LedgerService.goalInput(profile, dayKey: "2026-03-10")).goalML }

        SharedStore.defaults.set(try JSONEncoder().encode(CachedWeather(dayKey: "2026-03-10", weather: hot)), forKey: key)
        XCTAssertEqual(goal(profile), 2_800)
        profile.reminders.adaptToHeat = false
        XCTAssertEqual(goal(profile), 2_500)
        profile.reminders.adaptToHeat = true
        SharedStore.defaults.set(try JSONEncoder().encode(CachedWeather(dayKey: "2026-03-09", weather: hot)), forKey: key)
        XCTAssertEqual(goal(profile), 2_500)
        SharedStore.defaults.set(try JSONEncoder().encode(hot), forKey: key)
        XCTAssertEqual(goal(profile), 2_500)
    }
}

/// Every process must find the same App Group whatever the identifier prefix.
final class SharedStoreIDTests: XCTestCase {
    func testBaseIDFromEachTarget() {
        XCTAssertEqual(SharedStore.baseID(from: "com.example.sip"), "com.example.sip")
        XCTAssertEqual(SharedStore.baseID(from: "com.sendiwkithnada.sip.widgets"), "com.sendiwkithnada.sip")
        XCTAssertEqual(SharedStore.baseID(from: "com.sipco.sip.watchkitapp.widgets"), "com.sipco.sip")
        XCTAssertEqual(SharedStore.baseID(from: "unrelated"), "com.example.sip")
    }
}
