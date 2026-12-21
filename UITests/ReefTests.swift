import XCTest

/// U3 Reef: Today and Reef read one world (TU3.01). Reef never syncs the world itself, so a glass logged on
/// Today reaching the Reef's flock proves the two tabs share it.
@MainActor
final class ReefTests: XCTestCase {
    func testTodayAndReefShareTheWorld() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0201"]  // no fish yet; the flock caps at six
        app.launch()
        let scene = app.descendants(matching: .any)["08.scene"]
        let water = app.descendants(matching: .any)["04.vessel"]
        XCTAssert(water.waitForExistence(timeout: 10))

        app.tabBars.buttons["Reef"].tap()
        XCTAssert(scene.waitForExistence(timeout: 5))
        let before = scene.value as? String
        XCTAssert(app.descendants(matching: .any)["08.levelChip"].exists)

        app.tabBars.buttons["Today"].tap()
        XCTAssert(water.waitForExistence(timeout: 5))
        // Two bottles clear the first-day threshold (a quarter of the goal) whichever day the fixture is.
        let bottle = app.buttons["04.quickAdd500"]
        bottle.tap()
        sleep(1)
        bottle.tap()
        sleep(1)

        app.tabBars.buttons["Reef"].tap()
        XCTAssert(scene.waitForExistence(timeout: 5))
        var after = scene.value as? String
        for _ in 0..<10 where after == before {
            usleep(300_000)
            after = scene.value as? String
        }
        XCTAssertNotEqual(after, before, "the glass logged on Today did not reach the Reef's flock")
    }
}
