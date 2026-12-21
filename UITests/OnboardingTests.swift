import XCTest

/// TU4.02: the onboarding steps on the shared scene still lead from the splash to Today.
/// Buttons are found by label: the `screen.NN` id on each step overrides its children's ids.
final class OnboardingTests: XCTestCase {
    func testSplashToTodayOnTheSharedScene() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0101"]
        app.launch()
        // The splash moves on by itself after about 1.6 s; a tap also skips it.
        let start = app.buttons["Get started"]
        XCTAssert(start.waitForExistence(timeout: 6), "welcome did not follow the splash")
        start.tap()
        app.buttons["Start sipping"].tap()
        XCTAssert(app.buttons["Continue"].waitForExistence(timeout: 3))
        app.buttons["Continue"].tap()
        XCTAssert(app.buttons["Not now"].waitForExistence(timeout: 3))
        app.buttons["Not now"].tap()
        XCTAssert(app.buttons["Log your first glass"].waitForExistence(timeout: 3))
        app.buttons["Log your first glass"].tap()
        XCTAssert(app.tabBars.buttons["Today"].waitForExistence(timeout: 5), "onboarding did not finish into Today")
    }

    func testBackReturnsToTheGoalStep() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0104"]
        app.launch()
        XCTAssert(app.buttons["Back"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()
        XCTAssert(app.buttons["Start sipping"].waitForExistence(timeout: 3))
    }
}
