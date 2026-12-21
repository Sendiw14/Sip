import XCTest

/// U2 Today: tap to log, hold to pour, cancel a pour, scroll to dive and back (7.2, M-06).
@MainActor
final class TodayTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0202"]
        app.launch()
        XCTAssert(water.waitForExistence(timeout: 10))
    }

    private var water: XCUIElement { app.descendants(matching: .any)["04.vessel"] }

    /// "Hydration, 1,450 of 2,500 millilitres, 58 percent" gives 1450.
    private func total() -> Int {
        let label = water.label
        let digits = label.drop { !$0.isNumber }.prefix { $0.isNumber || $0 == "," }
        return Int(digits.replacingOccurrences(of: ",", with: "")) ?? -1
    }

    private func waitForTotal(_ change: (Int) -> Bool) -> Int {
        var now = total()
        for _ in 0..<20 where !change(now) {
            usleep(250_000)
            now = total()
        }
        return now
    }

    func testTapLogsAGlass() {
        let before = total()
        water.tap()
        let after = waitForTotal { $0 != before }
        XCTAssertGreaterThan(after, before)
    }

    func testHoldToPourLogsWhatWasPoured() {
        let before = total()
        let point = water.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        point.press(forDuration: 2.2, thenDragTo: water.coordinate(withNormalizedOffset: CGVector(dx: 0.51, dy: 0.3)))
        let after = waitForTotal { $0 != before }
        // 2.2 s is 25 + 204 ml, in 10 ml steps; allow for the press timing.
        XCTAssert((120...320).contains(after - before), "poured \(after - before)")
    }

    func testPourReleasedAboveTheWaterLogsNothing() {
        let before = total()
        let point = water.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        point.press(forDuration: 1.5, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)))
        sleep(2)
        XCTAssertEqual(total(), before)
    }

    func testScrollDivesAndComesBack() {
        let collapsed = app.descendants(matching: .any)["04.collapsedHeader"]
        XCTAssertFalse(collapsed.exists)
        app.swipeUp()
        XCTAssert(collapsed.waitForExistence(timeout: 3), "header did not collapse")
        app.swipeDown()
        app.swipeDown()
        var gone = false
        for _ in 0..<10 where !gone {
            usleep(300_000)
            gone = !collapsed.exists
        }
        XCTAssert(gone, "header did not restore")
    }

    /// Undo stays in reach on a page pushed from Today, and there is only ever one toast.
    func testUndoShowsOnAPushedPage() {
        let before = total()
        water.tap()
        let undo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Undo'"))
        XCTAssert(undo.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(undo.count, 1)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Goal'")).firstMatch.tap()
        XCTAssert(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(undo.count, 1)
        undo.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertEqual(waitForTotal { $0 == before }, before)
    }

    func testQuickAddSitsAboveTheTabBar() {
        let quick = app.buttons["04.quickAdd250"]
        let bar = app.tabBars.firstMatch
        XCTAssert(quick.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(quick.frame.maxY, bar.frame.minY)
    }
}
