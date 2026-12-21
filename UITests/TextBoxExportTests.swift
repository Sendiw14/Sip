import XCTest

/// Exports a screenshot and the frame of every visible text for `scripts/contrast_probe.py` (TU1.08, 9.3).
/// Run with `TEST_RUNNER_SHOT_DIR=<dir>`; one PNG and one JSON per page.
@MainActor
final class TextBoxExportTests: XCTestCase {
    private let pages: [(name: String, args: [String])] = [
        ("S0202-day", ["-SipFixture", "S0202"]),
        ("S0207-night", ["-SipFixture", "S0207"]),
        // U2 Today in every lighting and state (TU2.01, TU2.02).
        ("S0201-morning", ["-SipFixture", "S0201", "-SipSceneTime", "4"]),
        ("S0202-hot", ["-SipFixture", "S0202", "-SipLighting", "hot", "-SipSceneTime", "4"]),
        ("S0202-twilight", ["-SipFixture", "S0202", "-SipLighting", "twilight", "-SipSceneTime", "4"]),
        ("S0202-night", ["-SipFixture", "S0202", "-SipLighting", "night", "-SipSceneTime", "4"]),
        ("S0203-pour", ["-SipFixture", "S0203", "-SipSceneTime", "4"]),
        ("S0205-flood", ["-SipFixture", "S0205", "-SipSceneTime", "4"]),
        ("S0206-dive", ["-SipFixture", "S0206", "-SipSceneTime", "4"]),
        ("S0208-hot-day", ["-SipFixture", "S0208", "-SipSceneTime", "4"]),
        ("S0209-light-day", ["-SipFixture", "S0209", "-SipSceneTime", "4"]),
        ("S0210-offline", ["-SipFixture", "S0210", "-SipSceneTime", "4"]),
        ("S0501-reef", ["-SipFixture", "S0501"]),
        ("S0502-reef-night", ["-SipFixture", "S0502"]),
        ("glass-day", ["-SipFixture", "figmaDay", "-SipGallery", "glass", "-SipLighting", "day", "-SipSceneTime", "12"]),
        ("glass-night", ["-SipFixture", "figmaDay", "-SipGallery", "glass", "-SipLighting", "night", "-SipSceneTime", "12"]),
    ] + TextBoxExportTests.lightingSweep + TextBoxExportTests.duoAndPlus

    /// TU7c.F: the Duo glasses, challenge banner, pearls, paywall cards and share card after the pack restyle.
    static let duoAndPlus: [(name: String, args: [String])] = ["S0601", "S0602", "S0604", "S0605", "S0606", "S0607", "S0801", "S0803"].map { id in
        ("f-\(id)", ["-SipFixture", id, "-SipSceneTime", "4"])
    }

    /// TU7.03: every scene screen in each lighting the scene can take (dawn and dusk share twilight).
    static let lightingSweep: [(name: String, args: [String])] = ["S0202", "S0206", "S0301", "S0205", "S0501", "S0101", "S0802"].flatMap { id in
        ["day", "hot", "twilight", "night"].map { light in
            ("u7-\(id)-\(light)", ["-SipFixture", id, "-SipLighting", light, "-SipSceneTime", "4"])
        }
    }

    func testExportTextBoxes() throws {
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOT_DIR"], "Set TEST_RUNNER_SHOT_DIR")
        let only = ProcessInfo.processInfo.environment["SHOT_ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        for page in pages where only?.contains(page.name) ?? true {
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
