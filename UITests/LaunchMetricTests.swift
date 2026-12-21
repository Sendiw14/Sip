import XCTest

/// Section 10: launch no slower than before the upgrade by more than 10 percent. Run on demand
/// (`-only-testing:SipUITests/LaunchMetricTests`); the result is recorded in docs/evidence/sip2/perf.md.
final class LaunchMetricTests: XCTestCase {
    func testLaunch() throws {
        // Only when asked: `TEST_RUNNER_SIP_LAUNCH_METRIC=1 xcodebuild test ...`, so verify stays fast.
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIP_LAUNCH_METRIC"] != nil)
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments = ["-SipFixture", "figmaDay"]
            app.launch()
        }
    }
}
