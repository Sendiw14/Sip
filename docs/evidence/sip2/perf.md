# TU7.02 Performance (upgrade prompt section 10)

Measured on 2026-12-21 on the "SPLIT iPhone 17 Pro" simulator (402 by 874 pt). The simulator is not a phone: every phone row stays Unverified until the owner runs it (U-09, U-10).

| Metric | Target | Result | Status |
|---|---|---|---|
| Today and Reef frame pacing | 60 fps with up to 24 creatures | 59.4 and 59.8 frames a second on the simulator (the counts below over 30 s) | Unverified on a phone |
| Scene draw time per frame | Under 6 ms, simulator Release build | Today: p50 0.34 ms, p95 0.67 ms, max 27.18 ms. Reef garden: p50 0.48 ms, p95 0.82 ms, max 20.47 ms | Met (p95). The single max frame is the first frame, which loads the art |
| Static layer cache | Redrawn only on size, lighting or reef change; zero redraws at rest over 10 s | 0 static redraws over 30 s on both pages | Met |
| Art memory | Under 40 MB | Not measured (Instruments Allocations on a phone) | Unverified |
| Idle cost | No frames while no scene is visible | The world pauses on Insights and You (`hiddenTab`), in the background and, since TU7.02, under a full-screen cover (`cover`, which was defined but never set). `SceneEngineTests.testFramesStepOnlyWhileRunning` checks that each reason stops the world | Met in code and unit test; the RootView wiring has no UI test |
| Log latency | Tap to number under 100 ms | `TodayFlowTests.testLogLatency` asserts under 50 ms a log; passes in verify | Met (model write; on-screen time Unverified) |
| Launch | No more than 10 percent slower than before the upgrade | Before (3cecb69): 2.632 s average of 5 (RSD 2.9%). After: 2.873 s (RSD 4.2%). Up 9.2 percent | Met, with little margin. Debug simulator builds; the phone run is the owner's |
| Shader cost | Ripple and shimmer never active with the flood particles | `SceneView.drawWater` skips ripple and shimmer while `flood > 0` (added in TU7.02). The Today scene behind the flood is not paused, because the flood draws its own scene with the same world | Met in code |

Raw outputs: `perf/budget-release.txt`, `perf/launch-before-3cecb69.txt`, `perf/launch-after.txt`.

## How

- **Draw time.** Release build, Gallery pages `-SipFixture figmaDay -SipGallery budget` and `budgetReef`. Each page resets the counters, waits 30 s and prints them (frames, static redraws, p50, p95 and max draw time). A Release build ignores launch arguments since TU7d.K, so to repeat this add `SWIFT_ACTIVE_COMPILATION_CONDITIONS=SIP_LAUNCH_ARGUMENTS` to the `xcodebuild` command.
  - Today: frames 1781.
  - Reef: frames 1793.
- **Launch.** `UITests/LaunchMetricTests.swift` uses `XCTApplicationLaunchMetric` and runs only with `TEST_RUNNER_SIP_LAUNCH_METRIC=1`, so verify stays fast. The same file was run in a worktree of the pre-upgrade commit 3cecb69 and on this branch, on the same simulator, back to back.

## Level of detail

The section 10 thresholds (layers stop above 24 creatures, half rate above 40) never trigger. The scene draws at most 12 fish (`SipConfig.fishDrawCap`, `[assumed]`), plus the jelly and the turtle. No level-of-detail code was added. If the cap is ever raised above 24, the thresholds must be built then.

## Not done

- Instruments Animation Hitches and Allocations on a phone.
- A launch run on a phone.
