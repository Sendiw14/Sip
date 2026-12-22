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

    /// From the first glass to past the goal: the undo toast never lies on a card, the header, quick add or the tab bar.
    /// The room for it differs at every water level, least of all on a 667 pt screen.
    func testUndoToastCoversNothingAtAnyWaterLevel() throws {
        app.terminate()
        app.launchArguments = ["-SipFixture", "newUser", "-SipClock", "2026-12-14T13:10:00", "-SipHoldToast", "YES"]
        app.launch()
        let quick = app.buttons["04.quickAdd250"]
        XCTAssert(quick.waitForExistence(timeout: 10))
        let undo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Undo'"))
        for glass in 1...11 {
            quick.tap()
            let done = app.buttons["Done"]
            if glass >= 9, done.waitForExistence(timeout: 3) {
                done.tap()
                _ = done.waitForNonExistence(timeout: 3)
                continue
            }
            XCTAssert(undo.firstMatch.waitForExistence(timeout: 5), "no toast after glass \(glass)")
            // Past the spring of the water and the cards.
            sleep(1)
            // One snapshot, so every frame is from the same moment.
            let buttons = Self.buttons(in: try app.snapshot())
            let toasts = buttons.filter { $0.identifier == "04b.undo" }
            XCTAssertEqual(toasts.count, 1, "glass \(glass): \(toasts.map(\.frame))")
            guard let toast = toasts.first?.frame else { continue }
            for other in buttons where !["04b.undo", "04.vessel"].contains(other.identifier) && !other.frame.isEmpty {
                let overlap = min(other.frame.maxY, toast.maxY) - max(other.frame.minY, toast.minY)
                XCTAssertLessThanOrEqual(overlap, 1, "glass \(glass): the toast \(toast) lies on \(other.label) \(other.frame)")
            }
        }
    }

    /// Stops at each button: the toast is one combined button with its Undo inside.
    private static func buttons(in element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.elementType == .button ? [element] : element.children.flatMap(buttons)
    }

    func testQuickAddSitsAboveTheTabBar() {
        let quick = app.buttons["04.quickAdd250"]
        let bar = app.tabBars.firstMatch
        XCTAssert(quick.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(quick.frame.maxY, bar.frame.minY)
    }
}
