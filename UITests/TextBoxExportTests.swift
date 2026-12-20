import XCTest

/// Exports a screenshot and the frame of every visible text for `scripts/contrast_probe.py` (TU1.08, 9.3).
/// Run with `TEST_RUNNER_SHOT_DIR=<dir>`; one PNG and one JSON per page.
@MainActor
final class TextBoxExportTests: XCTestCase {
    private let pages: [(name: String, args: [String])] = [
        ("S0202-day", ["-SipFixture", "S0202"]),
        ("S0207-night", ["-SipFixture", "S0207"]),
        ("S0501-reef", ["-SipFixture", "S0501"]),
        ("S0502-reef-night", ["-SipFixture", "S0502"]),
        ("glass-day", ["-SipFixture", "figmaDay", "-SipGallery", "glass", "-SipLighting", "day", "-SipSceneTime", "12"]),
        ("glass-night", ["-SipFixture", "figmaDay", "-SipGallery", "glass", "-SipLighting", "night", "-SipSceneTime", "12"]),
    ]

    func testExportTextBoxes() throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOT_DIR"], "Set TEST_RUNNER_SHOT_DIR")
        for page in pages {
            let app = XCUIApplication()
            app.launchArguments = page.args
            app.launch()
            sleep(4)
            let shot = XCUIScreen.main.screenshot()
            // Text under the tab bar is covered, not shown, so it is not measured.
            let bar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .null
            let boxes: [[String: Any]] = app.staticTexts.allElementsBoundByIndex.compactMap { e in
                guard e.exists, !e.frame.isEmpty, !e.frame.intersects(bar) else { return nil }
                let f = e.frame
                return ["label": e.label, "x": f.minX, "y": f.minY, "w": f.width, "h": f.height]
            }
            let out: [String: Any] = ["page": page.name, "scale": shot.image.scale, "boxes": boxes]
            let base = URL(fileURLWithPath: dir).appending(path: page.name)
            try shot.pngRepresentation.write(to: base.appendingPathExtension("png"))
            try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]).write(to: base.appendingPathExtension("json"))
            app.terminate()
        }
    }
}
