import XCTest

/// Allows Sip's Health access on the simulator through Sip's own screen, so `HealthTests` can write to the real Health
/// store. `scripts/verify.sh` runs it before the unit tests. The system sheet comes up only once per install.
@MainActor
final class HealthAccessTests: XCTestCase {
    func testContinueConnectsHealth() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "figmaDay", "-SipOpen", "connectHealth"]
        app.launch()
        let next = app.buttons["Continue"]
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        next.tap()
        // The sheet belongs to the system, but is drawn inside the app.
        let topics = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Select All'")).firstMatch
        if topics.waitForExistence(timeout: 20) {
            topics.tap()
            // The system's own Continue is at the foot of its page.
            app.swipeUp(velocity: .fast)
            let onward = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Continue'")).allElementsBoundByIndex.last { $0.isHittable }
            onward?.tap()
            // Its second page asks how much to share; Allow stays off until one is chosen.
            let past = app.staticTexts["All Recorded Data and Future Data"]
            if past.waitForExistence(timeout: 10) { past.tap() }
            app.buttons["Allow"].firstMatch.tap()
        }
        // Sip closes its own sheet only when Health says yes; until then a sheet still covers the tab bar.
        let today = app.tabBars.buttons["Today"]
        XCTAssertTrue(app.staticTexts["Health Access"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Connect Apple Health"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(today.waitForExistence(timeout: 10) && today.isHittable)
    }
}
