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

    /// Starting a run stored its time for good, and "Before your run" then showed every day.
    func testRunIsOverOnceStarted() {
        let m = model()
        m.updateProfile { $0.runAt = m.now.addingTimeInterval(3_600) }
        XCTAssertNotNil(m.preRun, "still ahead today")
        m.updateProfile { $0.runAt = m.now }
        XCTAssertNil(m.preRun, "started")
        m.updateProfile { $0.runAt = m.now.addingTimeInterval(86_400) }
        XCTAssertNil(m.preRun, "not today")
    }

    /// The delete sheet offers the export first, so it has to hold everything the person entered.
    func testExportHasDrinksAndCheckIns() throws {
        let m = model()
        _ = m.log(.water, volumeML: 250)
        let files = m.exportCSV()
        XCTAssertEqual(files.count, 2)
        for file in files { XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).isEmpty) }
    }

    func testLogLatency() {
        let m = model()
        let start = ContinuousClock.now
        for _ in 0..<20 { _ = m.log(.water, volumeML: 50) }
        let each = (ContinuousClock.now - start) / 20
        XCTAssertLessThan(each, .milliseconds(50), "a log took \(each)")
    }
}

/// TU7c.G: every GoalEngine line splits into the pack's row (title, working, value) without losing a number.
@MainActor
final class GoalExplainerRowTests: XCTestCase {
    func testRows() {
        let lines = GoalEngine.goal(GoalInput(weightKg: 63, activity: .active, climate: .warm)).lines
        let rows = lines.map(GoalExplainerView.row)
        XCTAssertEqual(rows[0].title, "Body"); XCTAssertEqual(rows[0].detail, "63 kg x 35 ml"); XCTAssertEqual(rows[0].value, "2,205 ml")
        XCTAssertEqual(rows[1].title, "Activity"); XCTAssertEqual(rows[1].detail, "Active"); XCTAssertEqual(rows[1].value, "+300 ml")
        XCTAssertEqual(rows[2].title, "Warm place"); XCTAssertNil(rows[2].detail); XCTAssertEqual(rows[2].value, "Included")
        XCTAssertEqual(rows[3].title, "Hot day extra"); XCTAssertEqual(rows[3].detail, "Only on hot days"); XCTAssertEqual(rows[3].value, "up to 400 ml")
        XCTAssertEqual(rows[4].title, "Rounded"); XCTAssertEqual(rows[4].value, "2,500 ml")
        let doctor = GoalExplainerView.row(GoalEngine.goal(GoalInput(weightKg: 63, activity: .active, climate: .warm, doctorLimitML: 2_000)).lines[0])
        XCTAssertEqual(doctor.title, "Set by your doctor"); XCTAssertEqual(doctor.value, "2,000 ml a day")
    }
}
