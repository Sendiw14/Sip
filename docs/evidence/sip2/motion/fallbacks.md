# TU7.01 Moment fallbacks

Each moment has a Reduce Motion still and a Low Power still in this folder, named `M-xx-<fixture>-reduce-motion.png` and `M-xx-<fixture>-low-power.png`.

## How the stills were made

- **Reduce Motion:** the simulator's own setting (`defaults write com.apple.Accessibility ReduceMotionEnabled`).
  - Proof that the app sees it: on S0501, two frames one second apart differ in 0 pixels with the setting on and 229,471 pixels with it off.
- **Low Power:** the simulator has no Low Power Mode. A debug-only launch argument, `-SipLowPower YES`, makes `ReefWorld.frameInterval` report 30 frames a second, exactly as Low Power Mode or a serious thermal state does. Every Low Power branch in the app reads that one value.
- **No Metal:** the app uses no Metal shaders (no `layerEffect`, `distortionEffect` or `.metal` files). Every effect is drawn with `Canvas` or plain SwiftUI, so there is no separate no-Metal path to test. The ripple and shimmer the spec suggested as shaders were built in `Canvas` instead.

Stills show the resting state with the fallback active. They do not show feel or timing (U-10). Fallbacks that only change timing, such as 30 frames a second, look the same as the normal still.

## Moments

| Moment | Fixture | Reduce Motion fallback (spec 7) | Where | Low Power fallback (spec 7) | Where |
|---|---|---|---|---|---|
| M-01 Living surface | S0202 | Still surface; level changes with a 0.15 s fade | `TodayView` scene timeline paused; level animation 0.15 s | 30 fps, no tilt | `ReefWorld.frameInterval`; `TodayView.startTilt` stops tilt |
| M-02 Tap to log | S0204 | Number and level change in place | `TodayView.log(_:at:)`, no animation | No ripple | `TodayView`: the ripple only runs when `frameInterval == nil` |
| M-03 Hold to pour | S0303 | Works without the stream animation | `PourStream`: no stream under Reduce Motion | 30 fps | `PourStream` timeline uses `frameInterval` |
| M-04 Fish arrive | S0202 | Fades in at its place | `ReefWorld.sync(arriveInPlace:)` | Same as normal | none |
| M-05 Sky follows the day | S0207 | Same (slow) | none | Same | none |
| M-06 Scroll to dive | S0206 | Header swaps without the camera move | `TodayView`: camera `.dive(0)` under Reduce Motion | Same as normal | none |
| M-07 Goal flood | S0205 | Section 7.3 still | `GoalReachedView` Reduce Motion branch | No particles | `GoalReachedView`: no `BubbleBurst` |
| M-08 Dive in | S0501 | Cross-fade | `ReefView.diveIn` | Cross-fade | `ReefView.diveIn` |
| M-09 Schooling | S0501 | Still poses | `ReefWorld.frame` does not step | 30 fps | `SceneView` timeline |
| M-10 Tap a fish | S0503 tag | Tag appears without the turn | `ReefView` tag transition is opacity | Same | none |
| M-11 New arrival | S0504 | It appears | `ReefWorld.sync(arriveInPlace:)` | Same | none |
| M-12 Heat shimmer | S0208 | Hidden | `SceneView` crest; `HeatDayCard` | Hidden | Same two places (the hot-day card was fixed in TU7.01) |
| M-13 Look around | S0501 | Cut (D-42): Reef has no pan or gyroscope shift, so there is nothing to fall back from. Today's tilt stops under Reduce Motion | `TodayView.startTilt` | Cut (D-42); Today's tilt stops | `TodayView.startTilt` |
| M-14 Reef swim | S0503 | Chrome stays | `ReefView.canSwim` | Same | none |
| M-15 Splash | S0101 | Wordmark fades in | `Onboarding` splash: no drop, wordmark fades | Same | none |
| M-16 Numbers and charts | S0401 | Instant | `InsightsView`, `DrawIn` | Same | none |
| M-17 Duo splash | S0606 | No ripple | `DuoView` overlay | No ripple | Same overlay (fixed in TU7.01) |
| M-18 Pearl | S0607 | Tap steps the angle | `PearlsView` rotation | Same | none |
| M-19 Plus welcome | S0802 | Cross-fade to night | `PlusWelcomeView.crossFade` | Cross-fade | Same (now reads `frameInterval`, so the thermal state counts too) |

## Fixed in TU7.01

- **M-12:** the hot-day card's shimmer now hides under Low Power too. It used to hide only under Reduce Motion.
- **M-17:** the Duo splash ripple is not drawn under Low Power. It used to be drawn.
- **M-19:** Plus welcome reads `ReefWorld.frameInterval` instead of `isLowPowerModeEnabled` alone, so a hot phone also cross-fades.

## Unverified

- Low Power Mode on a real phone (the debug argument stands in for it).
- Timing and feel of every fallback (U-10).
