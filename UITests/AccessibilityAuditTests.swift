import XCTest

/// Walks every screen with sample data and runs Xcode's accessibility audit on each
/// (labels, contrast, Dynamic Type clipping, hit regions, traits). Issues are printed as
/// `AUDIT|<screen>|<type>|<element>|<description>` and the test fails if any are found.
/// Run it once per simulator appearance and text size to cover light, dark and large text.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    private var app: XCUIApplication!
    private var issues: [String] = []

    override func setUp() {
        continueAfterFailure = true
    }

    private func launch(_ fixture: String = "figmaDay", plus: Bool = true, open: String? = nil, offline: Bool = false, clock: String? = nil) {
        app = XCUIApplication()
        // Scenes held at one time, so text over a moving reef is measured on the same frame every run (D-57).
        app.launchArguments = ["-SipFixture", fixture, "-SipPlus", plus ? "YES" : "NO", "-SipSceneTime", "4"]
        if let measureSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", measureSize] }
        if let clock { app.launchArguments += ["-SipClock", clock] }
        if offline { app.launchArguments += ["-SipOffline", "YES"] }
        if let open { app.launchArguments += ["-SipOpen", open] }
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 10)
        sleep(3)
    }

    /// To check flagged lines by measuring them (gate-D.md): TEST_RUNNER_MEASURE_DIR=<folder> saves the pixels of every
    /// contrast flag there; with TEST_RUNNER_MEASURE_SIZE=<content size> each screen instead lists its text heights at that size.
    private let measureDir = ProcessInfo.processInfo.environment["MEASURE_DIR"]
    private let measureSize = ProcessInfo.processInfo.environment["MEASURE_SIZE"]

    private func audit(_ screen: String, sheet: Bool = false) {
        if measureSize != nil {
            if sheet { expandSheet() }
            for text in app.staticTexts.allElementsBoundByIndex.map({ ($0.label, $0.frame) }) {
                print("SIZE|\(screen)|\(text.0)|\(text.1.width)x\(text.1.height)")
            }
            return
        }
        do {
            let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .null
            let navButtons = Set(app.navigationBars.buttons.allElementsBoundByIndex.map(\.frame.debugDescription))
            // The Dynamic Type checks change the text size while they run, which moves frames for the
            // other checks, so they run last in a second pass.
            let sizeChecks: XCUIAccessibilityAuditType = [.dynamicType, .textClipped]
            // Contrast, labels and hit regions are checked at the height a sheet opens at. The search for text that VoiceOver
            // cannot reach waits for full height: over a part-height sheet it finds the dimmed page behind, which a modal hides.
            let atRest = XCUIAccessibilityAuditType.all.subtracting(sizeChecks)
            let passes = sheet ? [atRest.subtracting(.elementDetection), .elementDetection, sizeChecks] : [atRest, sizeChecks]
            for types in passes {
            if sheet, types == .elementDetection { expandSheet() }
            try app.performAccessibilityAudit(for: types) { issue in
                let frame = issue.element?.frame ?? .null
                // The contrast audit cannot read text through system Liquid Glass (the floating tab bar
                // and navigation bar buttons); those pixels are checked by hand instead.
                if issue.auditType == .contrast, frame.intersects(tabBar) || navButtons.contains(frame.debugDescription) { return true }
                let label = issue.element?.label ?? "-"
                let type = Self.name(issue.auditType)
                if issue.auditType == .contrast, let dir = self.measureDir, let element = issue.element, element.isHittable || element.exists {
                    let file = "\(screen)|\(label)".replacingOccurrences(of: "/", with: "-").prefix(90) + ".png"
                    try? element.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appending(path: String(file)))
                }
                self.issues.append("AUDIT|\(screen)|\(type)|\(label)|\(issue.compactDescription)|\(frame.isNull || frame.isInfinite ? "no frame" : "\(Int(frame.minX)),\(Int(frame.minY)),\(Int(frame.width))x\(Int(frame.height))")")
                return true
            }
            }
            sleep(1)
        } catch {
            issues.append("AUDIT|\(screen)|error|-|\(error.localizedDescription)")
        }
    }

    private static func name(_ type: XCUIAccessibilityAuditType) -> String {
        switch type {
        case .contrast: "contrast"
        case .elementDetection: "detection"
        case .hitRegion: "hitRegion"
        case .sufficientElementDescription: "description"
        case .dynamicType: "dynamicType"
        case .textClipped: "clipped"
        case .trait: "trait"
        default: "other(\(type.rawValue))"
        }
    }

    /// Pulls a part-height sheet to full height. At its part height the audit calls every text in it clipped, because it
    /// changes the text size without waiting for the sheet to grow with it.
    private func expandSheet() {
        let grabber = app.buttons["Sheet Grabber"].firstMatch
        guard grabber.waitForExistence(timeout: 5) else { return XCTFail("the sheet has no grabber to pull it up by") }
        let start = grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let before = grabber.frame.minY
        for _ in 0..<3 where grabber.frame.minY > before - 40 {  // a busy Mac can miss the drag
            start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)))
            sleep(2)
        }
    }

    private func element(_ prefix: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// Scrolls until the element with this label prefix can be tapped, then taps it.
    @discardableResult
    private func tap(_ prefix: String) -> Bool {
        let target = element(prefix)
        for _ in 0..<6 where !(target.exists && target.isHittable) { app.swipeUp() }
        for _ in 0..<8 where !(target.exists && target.isHittable) { app.swipeDown() }
        guard target.exists, target.isHittable else {
            issues.append("AUDIT|nav|missing|\(prefix)|could not reach; on \(app.navigationBars.firstMatch.identifier)")
            return false
        }
        target.tap()
        sleep(3)
        return true
    }

    private func tab(_ name: String) {
        let button = app.tabBars.buttons[name].firstMatch
        if !button.waitForExistence(timeout: 8) { print("TABDEBUG", app.debugDescription.prefix(3000)) }
        // The tab bar minimizes on scroll; scrolling back up brings the labels back.
        for _ in 0..<4 where !(button.exists && button.isHittable) { app.swipeDown() }
        button.tap()
        sleep(2)
    }

    private func back() {
        // Scene and hybrid pages hide the system bar and show a glass Back button (D-47).
        let bar = app.navigationBars.buttons.element(boundBy: 0)
        if bar.exists { bar.tap() } else { app.buttons["Back"].firstMatch.tap() }
        sleep(2)
    }

    private func visit(_ prefix: String, as screen: String) {
        if tap(prefix) { audit(screen); back() }
    }

    override func tearDown() {
        for line in issues { print(line) }
        print("AUDIT_TOTAL|\(issues.count)")
        XCTAssertTrue(issues.isEmpty, "\(issues.count) accessibility issues; see AUDIT lines")
    }

    func testTabsAndPushedScreens() {
        launch()
        audit("04 Today")
        tab("Insights"); audit("06 Insights")
        visit("This month", as: "19 Month")
        visit("Weekly recap", as: "07 Recap")
        visit("Your year in water", as: "33 Year")
        tab("Reef"); audit("08 Reef")
        tab("Insights"); app.swipeDown(); audit("Search")
        tab("You"); audit("10 You")
        visit("Daily goal", as: "52 Goal")
        visit("Reminders", as: "51 Reminders")
        visit("Duo", as: "28 Duo")
        visit("Your rhythm", as: "20 Rhythm")
        visit("How your goal works", as: "70 Goal explainer")
        visit("How drinks count", as: "71 Drink factors")
        if tap("Privacy and data") {
            audit("39 Privacy")
            visit("Privacy at a glance", as: "72 Glance")
            back()
        }
        if tap("Settings") {
            audit("11 Settings")
            visit("Reef theme", as: "32 Themes")
            visit("Drinks and cups", as: "09 Drinks")
            visit("Units", as: "37 Units")
            visit("Shortcuts and Siri", as: "38 Shortcuts")
            visit("Help and feedback", as: "40 Help")
        }
    }

    /// VoiceOver must hear the amount, not just "Amount".
    func testAmountAdjusts() {
        launch(open: "log")
        let amount = app.descendants(matching: .any)["Amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 8))
        XCTAssertEqual(amount.value as? String, "250 millilitres")
    }

    func testDuoChildren() {
        launch()
        tab("You")
        guard tap("Duo") else { return }
        visit("Pearls", as: "61 Pearls")
        visit("This week", as: "30 Challenges")
        visit("+ Invite", as: "29 Invite")
    }

    func testMoments() {
        for moment in ["log", "askSip", "forecast", "paywall", "splash", "streak", "recap", "energy", "connectHealth", "watchDiffers",
                       "pour", "scan", "camera", "run", "plusWelcome"] {
            launch(open: moment)
            audit("moment \(moment)", sheet: ["log", "askSip", "splash", "streak", "energy", "connectHealth"].contains(moment))
            app.terminate()
        }
        launch(plus: false, open: "paywall")
        audit("12 Paywall no Plus")
        app.terminate()
        launch("safety")
        audit("69 Too much water", sheet: true)
    }

    func testStates() {
        launch("lightDay"); audit("75 Light day")
        app.terminate()
        launch("heatDay"); audit("59 Hot day")
        app.terminate()
        launch(offline: true); audit("42 Offline")
        app.terminate()
        // Pinned like S0201: without a clock the lighting, and so the count, follows the hour the suite runs (D-57).
        launch("newUser", clock: "2026-12-13T07:10:00"); audit("16 New user")
        tab("You")
        visit("Duo", as: "81 Duo empty")
    }

    /// Not an audit: saves a PNG of every screen to $SHOT_DIR (run with TEST_RUNNER_SHOT_DIR=<folder>),
    /// in whichever appearance the simulator is set to.
    func testScreenshots() throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOT_DIR"], "Set TEST_RUNNER_SHOT_DIR")
        func shot(_ name: String) {
            sleep(1)
            let url = URL(fileURLWithPath: dir).appending(path: "\(name).png")
            do { try XCUIScreen.main.screenshot().pngRepresentation.write(to: url) } catch { issues.append("AUDIT|shot|write|\(name)|\(error)") }
        }
        func visitShot(_ prefix: String, _ name: String) {
            if tap(prefix) { shot(name); back() }
        }

        // Onboarding
        launch("fresh"); shot("01 Splash")
        sleep(4); shot("02 Welcome")
        if tap("Get started") { shot("03 Goal") }
        if tap("Start sipping") { shot("13 Permissions") }
        if tap("Continue") { shot("14 Sync") }
        if tap("Not now") { shot("15 Plan") }
        app.terminate()

        // Tabs and pushed screens
        launch()
        shot("04 Today")
        app.swipeUp(); shot("56 Today scrolled")
        app.swipeDown()
        tab("Insights"); shot("06 Insights")
        visitShot("This month", "19 Month")
        visitShot("Weekly recap", "07 Weekly recap")
        visitShot("Your year in water", "33 Year")
        tab("Reef"); shot("08 Reef")
        tab("Insights"); app.swipeDown(); shot("35 Search")
        tab("You"); shot("10 You")
        visitShot("Daily goal", "52 Daily goal")
        visitShot("Reminders", "51 Reminders")
        if tap("Duo") {
            shot("28 Duo")
            visitShot("Pearls", "61 Pearls")
            visitShot("Challenges", "30 Challenges")
            visitShot("+ Invite", "29 Invite")
            back()
        }
        visitShot("Your rhythm", "20 Rhythm")
        visitShot("Thirst forecast", "21 Thirst forecast")
        visitShot("How your goal works", "70 Goal explainer")
        visitShot("How drinks count", "71 Drink factors")
        if tap("Privacy and data") {
            shot("39 Privacy and data")
            visitShot("Privacy at a glance", "72 Privacy at a glance")
            back()
        }
        if tap("Settings") {
            shot("11 Settings")
            visitShot("Reef theme", "32 Reef themes")
            if tap("Drinks and cups") {
                shot("09 Drinks and cups")
                app.cells.firstMatch.tap(); sleep(2); shot("36 Edit drink")
                back(); back()
            }
            visitShot("Units", "37 Units")
            visitShot("Shortcuts and Siri", "38 Shortcuts and Siri")
            visitShot("Help and feedback", "40 Help and feedback")
        }
        app.terminate()

        // Sheets and full-screen moments
        for (moment, name) in [("log", "05 Log a drink"), ("askSip", "27 Ask Sip"), ("paywall", "12 Paywall"),
                               ("splash", "60 Splash"), ("streak", "24 Streak at risk"), 
                               ("energy", "22 Energy check-in"), ("connectHealth", "73 Connect Health"), ("pour", "25 Tilt to pour"),
                               ("scan", "26 Scan bottle"), ("camera", "49 Point at a drink"), ("run", "50 Run mode"),
                               ("plusWelcome", "54 Plus welcome")] {
            launch(open: moment); shot(name); app.terminate()
        }
        launch(plus: false, open: "paywall"); shot("12b Paywall without Plus"); app.terminate()

        // Day states
        launch("safety"); shot("69 Too much water"); app.terminate()
        launch("lightDay"); shot("75 Light day"); app.terminate()
        launch("heatDay"); shot("59 Hot day"); app.terminate()
        launch(offline: true); shot("42 Offline"); app.terminate()
        launch("newUser", clock: "2026-12-14T08:00:00"); shot("16 Morning")
        tab("You"); visitShot("Duo", "81 Duo empty"); app.terminate()
        launch()
        for _ in 0..<3 { element("Log 500 millilitres").tap(); sleep(1) }
        sleep(2); shot("23 Goal reached")
    }

    /// The screens `testScreenshots` does not reach. Same SHOT_DIR contract.
    func testScreenshotsExtra() throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOT_DIR"], "Set TEST_RUNNER_SHOT_DIR")
        func shot(_ name: String, wait: UInt32 = 1) {
            sleep(wait)
            let url = URL(fileURLWithPath: dir).appending(path: "\(name).png")
            do { try XCUIScreen.main.screenshot().pngRepresentation.write(to: url) } catch { issues.append("AUDIT|shot|write|\(name)|\(error)") }
        }
        func visitShot(_ prefix: String, _ name: String) { if tap(prefix) { shot(name); back() } }
        let morning = "2026-12-14T08:00:00"

        // Today through a day
        launch("newUser", clock: morning)
        shot("16 Morning")
        element("Log 250 millilitres").tap(); shot("58 Today ripple", wait: 0)
        shot("04b Today logged", wait: 2)
        app.swipeUp(); shot("57 Today your mix")
        app.terminate()
        launch(clock: "2026-12-13T23:15:00"); shot("17 Night"); app.terminate()
        launch()
        if tap("See your day") { shot("18 Day"); app.terminate() } else { app.terminate() }
        launch()
        app.swipeUp()
        if tap("Water, 250 millilitres") { shot("74 Edit a drink"); app.terminate() } else { app.terminate() }

        // Logging variants and the goal burst
        launch(open: "pour")
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.6); shot("25b Tilt to pour pouring")
        app.terminate()
        launch()
        for i in 0..<3 { element("Log 500 millilitres").tap(); if i == 2 { shot("23a Goal reached burst", wait: 0) } else { sleep(1) } }
        app.terminate()

        // Reef
        launch()
        tab("Reef")
        app.tap(); shot("08b Reef swim")
        if tap("Reefdex") {
            shot("31 Reefdex")
            if tap("Blue Tang") { shot("31b Reefdex species") }
        }
        app.terminate()

        // Insights sharing and the year
        launch()
        tab("Insights")
        if tap("Weekly recap") { if tap("Share") { shot("34 Share recap"); back() } }
        app.terminate()
        launch()
        tab("Insights")
        if tap("Your year in water") {
            if tap("Share your year") { shot("34b Share year"); back() }
            visitShot("Your year in the reef", "62 Your year in the reef")
        }
        app.terminate()

        // You: reminders, privacy, settings
        launch()
        tab("You")
        if tap("Reminders") { visitShot("Nudge limits", "76 Nudge limits") }
        app.terminate()
        launch()
        tab("You")
        if tap("Privacy and data") {
            if tap("Delete all my data") { shot("53 Delete all data") }
        }
        app.terminate()
        launch()
        tab("You")
        if tap("Settings") { visitShot("Smart bottle", "41 Smart bottle") }
        app.terminate()

        // First-day and offline states
        launch("newUser", clock: morning)
        tab("Insights"); shot("79 Insights first day")
        tab("Reef"); shot("80 Reef first day")
        app.terminate()
        launch(offline: true)
        tab("You")
        if tap("Duo") { shot("78 Duo offline") }
    }

    func testOnboarding() {
        launch("fresh")
        // A held scene keeps the splash on its last frame; a tap skips it, as a person can.
        app.tap()
        sleep(2)
        audit("02 Welcome")
        if tap("Get started") { audit("03 Goal") }
        if tap("Start sipping") { audit("13 Permissions") }
        if tap("Continue") { audit("14 Sync") }
        if tap("Not now") { audit("15 Plan") }
    }
}
