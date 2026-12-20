import XCTest

/// SP-U3 of Upgrade 02 (throwaway with the spike screen): holding the water arms pouring,
/// a drag scrolls, and neither steals the other.
@MainActor
final class PourScrollSpikeTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-SipSpike", "pour"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["spike.water"].waitForExistence(timeout: 10))
    }

    private var state: String { app.staticTexts["spike.state"].label }
    private var offset: Int { Int(app.staticTexts["spike.offset"].label.split(separator: " ").last ?? "") ?? -1 }
    /// A point in the water, below the 200 pt sky band.
    private func water(_ dy: CGFloat = 0) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0)).withOffset(CGVector(dx: 0, dy: 420 + dy))
    }

    /// Case 1: a still hold arms pouring and releasing logs the amount.
    func testHoldPours() {
        water().press(forDuration: 1.5)
        let logged = NSPredicate(format: "label BEGINSWITH 'logged'")
        expectation(for: logged, evaluatedWith: app.staticTexts["spike.state"])
        waitForExpectations(timeout: 3)
        let ml = Int(state.split(separator: " ").last ?? "") ?? 0
        XCTAssertGreaterThanOrEqual(ml, 30)
        XCTAssertEqual(offset, 0, "pouring must not scroll")
    }

    /// Case 2: moving first is a scroll and never arms pouring.
    func testDragScrolls() {
        app.descendants(matching: .any)["spike.water"].swipeUp(velocity: .slow)
        sleep(1)
        XCTAssertGreaterThan(offset, 100, "the drag should scroll")
        XCTAssertEqual(state, "idle", "a scroll must not pour")
    }

    /// Case 3: once armed, moving the finger keeps pouring and the content does not scroll.
    func testDragAfterArmingKeepsPouring() {
        water().press(forDuration: 0.6, thenDragTo: water(120), withVelocity: .slow, thenHoldForDuration: 0.6)
        let done = NSPredicate(format: "label BEGINSWITH 'logged'")
        expectation(for: done, evaluatedWith: app.staticTexts["spike.state"])
        waitForExpectations(timeout: 3)
        XCTAssertEqual(offset, 0, "an armed pour locks scrolling")
    }
}
