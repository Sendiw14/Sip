import ActivityKit
import XCTest
@testable import Sip

/// The Live Activity's +250 button runs QuickAddIntent; the activity must show the new total when it returns.
/// Uses the simulator's real store, and undoes the drink and ends the activity afterwards.
@MainActor
final class LiveActivityTests: XCTestCase {
    func testQuickAddUpdatesTheActivity() async throws {
        try XCTSkipUnless(ActivityAuthorizationInfo().areActivitiesEnabled, "Live Activities are off for Sip")
        let context = SharedStore.shared.mainContext
        await SipActivityController.start(LedgerService.snapshot(in: context), runAt: nil)
        let activity = try XCTUnwrap(Activity<SipActivityAttributes>.activities.first)
        let before = activity.content.state.countedML

        _ = try await QuickAddIntent(.water, 250).perform()
        let added = await settledTotal(activity, expecting: before + 250)
        XCTAssertEqual(added, before + 250)

        _ = try await UndoLastLogIntent().perform()
        let undone = await settledTotal(activity, expecting: before)
        XCTAssertEqual(undone, before)
        await SipActivityController.endAll()
    }

    /// `activity.content` is refreshed by the system shortly after `update` returns.
    private func settledTotal(_ activity: Activity<SipActivityAttributes>, expecting ml: Int) async -> Int {
        for _ in 0..<20 where activity.content.state.countedML != ml {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return activity.content.state.countedML
    }
}
