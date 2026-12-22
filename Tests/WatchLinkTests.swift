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
