# Owner to-do

Device checks and decisions only the owner can make (upgrade prompt section 15). Updated at each Gate.

## Open now

| When | Step | Status |
|---|---|---|
| Any time | Decide the art for the ten fallback species and the found Sea Turtle (list below; the prompt says eleven, the reef engine has ten without art): have them drawn in the Sip 2.0 style and delivered as SVG sets in the format of Appendix B, or ship with the fallback. A new set needs a manifest entry and `python3 -I scripts/import_art.py`, no code change. | Open |
| Gate B | Look at the derived dawn and dusk sky and the two derived reef themes in the Gallery: launch with `-SipFixture figmaDay -SipGallery lightings` and `-SipGallery themes`. | Open (shown from U1) |
| Gate B | Install the build on a phone and try the list that will be written here at Gate B. | Not yet (U2) |
| Before release | A dietitian or doctor reviews the drink factors, goal constants and the too-much-water limit. Set real prices and any trial in App Store Connect. Measure frame pacing, memory and energy with Instruments on a phone. Test widgets and the Live Activity on a locked phone. | Open |

## Species on the fallback (art pending)

Mint Wrasse, Coral Puff, Night Tetra, Sea Glass, Reef Ray, Lantern Fish, Amber Goby, Dusk Snapper, Sand Darter,
Kelp Pipefish (ten), and the found Sea Turtle (eleventh) (only its not-yet-found ghost is drawn). The list comes from
`ArtRegistry.artPending` and is checked by `Tests/ArtRegistryTests.swift`.

## Measured only on the simulator so far

- Scene draw time: p95 0.98 ms over 30 s, Debug build (`docs/evidence/sip2/u1/scene-budget.txt`). Frame pacing at 60 and 120 Hz on a phone is Unverified.

## Gate B: try Today on your phone (U2)

The build is on `main` after the U2 merge. Install it:

1. Connect the iPhone by cable and unlock it.
2. Open `Sip.xcodeproj` in Xcode, pick your iPhone as the run destination, and press Run.
3. If iOS says the developer is not trusted: Settings > General > VPN & Device Management, trust your Apple ID, then open Sip again.

What to try, and what to tell me about how it feels (haptics, tilt and smoothness are only testable on a phone):

1. The surface at rest: water level, fish, the slight lean when you tilt the phone.
2. One tap on the water: a ripple and a soft thud; a glass is logged.
3. A pour of about 300 ml: hold on the water, watch the stream and the rising water, feel the ticks, let go.
4. Cancel a pour: start one, drag above the waterline, let go. Nothing should be logged.
5. Scroll down to dive into today's sips, then back up.
6. Reach the goal: the flood, three beats of haptics, the coral bloom.
7. Steps 1 to 6 again with Settings > Accessibility > Motion > Reduce Motion on.
8. Steps 1 to 6 once in Low Power Mode.
9. With VoiceOver on, open the goal flood and check VoiceOver stays inside it (D-41).

`[derived]` rules shown so far, for your approval:
- ND-01 pinning rule: the hero sits on the waterline and pins to the screen top or bottom when the water is too low or high (`Scene.swift`).
- ND-02 twilight colours: the midpoint of dawn and dusk, #5A6BB8 to #FFD9B8 at the horizon.
- ND-06 reef themes: the same art with hue and light shafts shifted. Kelp forest and Lagoon are the two derived themes; see `docs/evidence/sip2/u3/S0507-kelp.png` and `S0507-lagoon.png`. Only the water changes colour; the far ridges and sand keep the coral reef colours.
- Layout on screens without a Figma frame: the goal line 46 pt below the date line, the empty line 90 pt above the tab bar.
- D-33: the seabed is drawn at 80 percent size on Today.
- D-37: where the morning, night and first-glass cards sit.
- D-40: white or ink text picked by measuring the sky; a light capsule where neither is readable.

## U2 status (2026-12-21, paused at the usage limit)

Branch `milestone/U2-today`, not merged. TU2.01 to TU2.08 are committed; TU2.09 and the merge are open.

Measured: SipCore 69 tests pass. SipTests pass, including the once-per-day flood test. The five UITests/TodayTests pass (tap, pour, cancel, dive and back, quick add above the tab bar).

Contrast probe (`docs/evidence/sip2/u2/contrast/probe.md`), still failing:
- S0205 flood: the Today texts covered by the flood are still in the UI-test tree. They measure about 1:1 because they are hidden under the flood. `accessibilityHidden` on the TabView did not remove them. VoiceOver is held by `isModal`, but that is not yet checked on a phone.
- S0202 twilight: the streak capsule box measures 2.13 against 3.0. This is likely the D-32 combined-box limit, not yet confirmed by eye.
- S0210 offline chip and the glass-day quiet card: D-32 combined boxes.
- S0501 and S0502 reef texts: U3 scope.

Still to do: TU2.09, decisions D-37 onward, a read-only review, `scripts/verify.sh full`, the merge into main with `--no-ff` (no push), and the Gate B phone test (rest, tap, pour of about 300 ml, cancel, dive, goal flood, then again with Reduce Motion on and in Low Power Mode). After that, U3 to U7.

## U4: what to try on a phone (no gate; add to the Gate C session)

These were built and checked on the simulator only. How they feel is Unverified until tried on a phone (U-10).

1. Fresh install: the launch screen is the sky colour, then the splash drop lands with one light tap and the wordmark settles (M-15). Tap the splash to skip it.
2. Onboarding: Get started, set a goal, Start sipping, Continue, Not now, Log your first glass. Back on the goal step goes back.
3. Plus paywall: the price lines and the trial line read right for your App Store Connect products. Buying Plus shows the day sky turning to night with the Moon Jelly and one success tap (M-19).
4. Duo: Send a splash shows a ripple (M-17). Pearls: drag the pearl, it keeps turning and settles with a tick (M-18).
5. Tilt to pour: tip the phone and the water rises with the number on its surface; level it and the pour stops.
6. Weekly recap, Your year, Year in the reef and the share card: the shared image shows your reef.
7. Repeat 1, 3 and 4 with Reduce Motion on and in Low Power Mode: no drop, no ripple, the pearl does not spin, and the Plus welcome cross-fades.
