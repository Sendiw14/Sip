import CloudKit
import SipCore
import XCTest
@testable import Sip

/// Duo rules that need no iCloud (13.2). The CloudKit calls themselves need two real accounts (SP-5).
@MainActor
final class DuoTests: XCTestCase {
    private func partner(_ id: String, circles: [String] = [CKCurrentUserDefaultName]) -> Partner {
        Partner(id: id, snapshot: DaySnapshot(displayName: id, dayKey: "2026-12-13", percent: 74, streak: 9, updatedAt: .now), history: [:], circles: circles)
    }

    func testStoppingOfflineKeepsThePartnerListed() async {
        let duo = InMemorySharing(partners: [partner("Maya")], online: false)
        let failed = await duo.remove(duo.partners[0])
        XCTAssertFalse(failed)
        XCTAssertEqual(duo.partners.map(\.id), ["Maya"])
        duo.isOnline = true
        let ended = await duo.remove(duo.partners[0])
        XCTAssertTrue(ended)
        XCTAssertTrue(duo.partners.isEmpty)
    }

    func testACircleEndsForEveryoneInItAndNobodyElse() {
        let all = [partner("Maya"), partner("Ben"), partner("Ana", circles: ["_ana"]), partner("Kim", circles: [CKCurrentUserDefaultName, "_ana"])]
        XCTAssertEqual(all.ending([CKCurrentUserDefaultName]).map(\.id), ["Ana", "Kim"])
        XCTAssertEqual(all.ending(["_ana"]).map(\.id), ["Maya", "Ben", "Kim"])
    }

    func testStopPublishingTakesTheSnapshotBack() async {
        let duo = InMemorySharing(partners: [partner("Maya")])
        await duo.publish(partner("Me").snapshot)
        XCTAssertNotNil(duo.published)
        let stopped = await duo.stopPublishing()
        XCTAssertTrue(stopped)
        XCTAssertNil(duo.published)
    }

    func testThreeSplashesADayAndYesterdayDoesNotCount() async {
        var maya = partner("Maya")
        maya.splashesSent = [.now.addingTimeInterval(-2 * 86_400)]
        let duo = InMemorySharing(partners: [maya])
        for _ in 0..<SplashLimit.perDay.value {
            let sent = await duo.sendSplash(to: maya)
            XCTAssertTrue(sent)
        }
        let fourth = await duo.sendSplash(to: maya)
        XCTAssertFalse(fourth)
    }

    func testAReceivedSplashIsToldOnce() {
        var maya = partner("Maya")
        let at = Date.now
        maya.receivedSplash(at: at.addingTimeInterval(-2 * 86_400))
        XCTAssertFalse(maya.splashWaits, "an old one is over")
        maya.receivedSplash(at: at)
        XCTAssertTrue(maya.splashWaits)
        maya.shownSplash = maya.lastSplash
        maya.receivedSplash(at: at)
        XCTAssertFalse(maya.splashWaits, "the same record read again")
    }

    func testSnapshotFromARecord() {
        let record = CKRecord(recordType: "DaySnapshot", recordID: CKRecord.ID(recordName: CloudSharing.dayName("_abc")))
        XCTAssertNil(CloudSharing.snapshot(from: record))
        record["displayName"] = ""
        record["dayKey"] = "2026-12-13"
        record["percent"] = 74
        record["streak"] = 9
        XCTAssertEqual(CloudSharing.snapshot(from: record)?.displayName, "Your friend")
        XCTAssertEqual(CloudSharing.snapshot(from: record)?.percent, 74)
        XCTAssertFalse(record.recordID.recordName.hasPrefix("_"), "CloudKit refuses such a name")
    }
}
