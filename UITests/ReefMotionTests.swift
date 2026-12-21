import XCTest

/// U3 Reef motion (TU3.02): the chrome fades when idle and comes back on a tap (M-14), a fish's tag opens the
/// species screen (M-10), and the garden camera stays inside the draw budget (section 10).
@MainActor
final class ReefMotionTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testChromeFadesWhenIdleAndTapBringsItBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0202"]
        app.launch()
        XCTAssert(app.tabBars.buttons["Reef"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Reef"].tap()
        let chip = app.descendants(matching: .any)["08.levelChip"]
        XCTAssert(chip.waitForExistence(timeout: 5))
        // Hidden chrome can stay in the UI-test tree (D-41), so the tab bar tells: it leaves with the chrome.
        let reefTab = app.tabBars.buttons["Reef"]
        var gone = false
        for _ in 0..<20 where !gone {
            usleep(500_000)
            gone = !reefTab.isHittable
        }
        XCTAssert(gone, "chrome did not fade after the idle time")
        app.descendants(matching: .any)["08.scene"].tap()
        var back = false
        for _ in 0..<10 where !back {
            usleep(300_000)
            back = reefTab.isHittable
        }
        XCTAssert(back, "a tap did not bring the chrome back")
    }

    func testFishTagOpensTheSpeciesScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0501", "-SipReefStill", "tag", "-SipSceneTime", "4"]
        app.launch()
        let tag = app.descendants(matching: .any)["08.fishTag"]
        XCTAssert(tag.waitForExistence(timeout: 10))
        XCTAssert(tag.label.contains("Blue Tang"), tag.label)
        tag.tap()
        XCTAssert(app.staticTexts["Blue Tang"].waitForExistence(timeout: 5), "species screen did not open")
    }

    /// TU3.04: Reef, Reefdex, a tile zooms into the species screen, and "Find it in your reef" returns to the reef.
    func testReefdexTileOpensSpeciesAndFindsItInTheReef() {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "S0202"]
        app.launch()
        XCTAssert(app.tabBars.buttons["Reef"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Reef"].tap()
        let dex = app.buttons["Reefdex"]
        XCTAssert(dex.waitForExistence(timeout: 5))
        dex.tap()
        let tile = app.buttons["Blue Tang"]
        XCTAssert(tile.waitForExistence(timeout: 5))
        tile.tap()
        XCTAssert(app.staticTexts["In your reef"].waitForExistence(timeout: 5), "species screen did not open")
        app.buttons["Find it in your reef"].tap()
        XCTAssert(app.descendants(matching: .any)["08.scene"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["In your reef"].exists)
        XCTAssertFalse(app.staticTexts["Reefdex"].exists)
    }

    func testReefSceneStaysInsideTheDrawBudget() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "figmaDay", "-SipGallery", "budgetReef"]
        app.launch()
        // The page's container identifier covers the report's own, so find it by its text.
        let report = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Measuring' OR label BEGINSWITH 'frames'")).firstMatch
        XCTAssert(report.waitForExistence(timeout: 10))
        var text = report.label
        for _ in 0..<40 where text.hasPrefix("Measuring") {
            sleep(1)
            text = report.label
        }
        print("BUDGET|reef|\(text)")
        let p95 = try XCTUnwrap(Double(text.firstMatch(of: /p95 ([0-9.]+) ms/)?.1 ?? ""), text)
        let redraws = try XCTUnwrap(Int(text.firstMatch(of: /static redraws ([0-9]+)/)?.1 ?? ""), text)
        XCTAssertLessThan(p95, 6, text)
        XCTAssertEqual(redraws, 0, text)
    }
}
