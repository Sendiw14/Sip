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
