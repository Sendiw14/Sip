import XCTest

/// Ask Sip's receipt before sending, and the bottle water line (S0304, S0306).
@MainActor
final class CaptureTests: XCTestCase {
    private func launch(_ moment: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-SipFixture", "figmaDay", "-SipPlus", "YES", "-SipSceneTime", "4", "-SipOpen", moment]
        app.launch()
        return app
    }

    private func attach(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testAskSipShowsTheReceiptThenLogsIt() {
        let app = launch("askSip")
        let field = app.textFields["Tell me what you drank"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let log = app.buttons["Log 644 ml"]
        XCTAssertFalse(log.exists)
        field.typeText("a coffee and two glasses of water")
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        attach("ask-typing")
        log.tap()
        let answer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Got it, all logged. Counts as 644 ml.'")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        XCTAssertFalse(log.exists)
        attach("ask-logged")
    }

    func testWaterLineFollowsADrag() {
        let app = launch("scan")
        let line = app.descendants(matching: .any)["Water line"].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        let before = line.value as? String
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
        XCTAssertNotEqual(line.value as? String, before)
        attach("scan-high")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)))
        XCTAssertEqual(line.value as? String, "0 percent full")
        attach("scan-empty")
    }
}
