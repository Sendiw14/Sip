import SipCore
import XCTest
@testable import Sip

/// U2: the goal flood plays once per day (7.3) and logging stays fast enough for a tap (TU2.03).
@MainActor
final class TodayFlowTests: XCTestCase {
    private func model() -> AppModel {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date(timeIntervalSince1970: 1_797_000_000))!
        return AppModel(inMemory: true, clock: { noon }, partners: [])
    }

    func testFloodPlaysOncePerDay() {
        let m = model()
        XCTAssertNil(m.celebration)
        // In glasses: one large log would trip the safety limiter, whose sheet takes priority over the flood.
        while m.countedToday + 250 < m.goalML { _ = m.log(.water, volumeML: 250, at: m.now) }
        XCTAssertNil(m.celebration, "under the goal: no flood")
        _ = m.log(.water, volumeML: m.goalML - m.countedToday)
        XCTAssertNotNil(m.celebration, "first crossing of the goal floods")
        m.celebration = nil
        _ = m.log(.water, volumeML: 250)
        XCTAssertNil(m.celebration, "later logs that day only update the number")
    }

    func testLogLatency() {
        let m = model()
        let start = ContinuousClock.now
        for _ in 0..<20 { _ = m.log(.water, volumeML: 50) }
        let each = (ContinuousClock.now - start) / 20
        XCTAssertLessThan(each, .milliseconds(50), "a log took \(each)")
    }
}
