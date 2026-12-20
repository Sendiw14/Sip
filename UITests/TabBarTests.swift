import XCTest

/// Upgrade prompt 11.4: four tabs and no search tab, search by pulling down in Insights, pushed screens hide the bar.
@MainActor
final class TabBarTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "figmaDay", "-SipPlus", "YES"]
        app.launch()
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 10))
    }

    func testFourTabsAndNoSearch() {
        let bar = app.tabBars.firstMatch
        XCTAssertEqual(bar.buttons.count, 4)
        for name in ["Today", "Insights", "Reef", "You"] { XCTAssert(bar.buttons[name].exists, "\(name) tab missing") }
        XCTAssertFalse(bar.buttons["Search"].exists)
    }

    func testPullingDownInInsightsShowsSearch() {
        app.tabBars.buttons["Insights"].tap()
        app.swipeDown()
        let field = app.searchFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Water")
        XCTAssert(app.otherElements["screen.35"].waitForExistence(timeout: 5) || app.collectionViews["screen.35"].exists
                  || app.descendants(matching: .any)["screen.35"].exists)
    }

    func testPushedScreenHidesTheBarAndPopShowsIt() {
        app.tabBars.buttons["Insights"].tap()
        app.buttons["Month"].firstMatch.tap()
        var hidden = false
        for _ in 0..<10 where !hidden {
            sleep(1)
            hidden = !app.tabBars.firstMatch.exists || !app.tabBars.firstMatch.isHittable
        }
        XCTAssert(hidden, "the tab bar shows on a pushed screen")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: 5))
        XCTAssert(app.tabBars.buttons["Insights"].isHittable)
    }
}
