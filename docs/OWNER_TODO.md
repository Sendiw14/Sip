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

## U2 status (2026-12-21, paused at the usage limit)

Branch `milestone/U2-today`, not merged. TU2.01 to TU2.08 are committed; TU2.09 and the merge are open.

Measured: SipCore 69 tests pass. SipTests pass, including the once-per-day flood test. The five UITests/TodayTests pass (tap, pour, cancel, dive and back, quick add above the tab bar).

Contrast probe (`docs/evidence/sip2/u2/contrast/probe.md`), still failing:
- S0205 flood: the Today texts covered by the flood are still in the UI-test tree. They measure about 1:1 because they are hidden under the flood. `accessibilityHidden` on the TabView did not remove them. VoiceOver is held by `isModal`, but that is not yet checked on a phone.
- S0202 twilight: the streak capsule box measures 2.13 against 3.0. This is likely the D-32 combined-box limit, not yet confirmed by eye.
- S0210 offline chip and the glass-day quiet card: D-32 combined boxes.
- S0501 and S0502 reef texts: U3 scope.

Still to do: TU2.09, decisions D-37 onward, a read-only review, `scripts/verify.sh full`, the merge into main with `--no-ff` (no push), and the Gate B phone test (rest, tap, pour of about 300 ml, cancel, dive, goal flood, then again with Reduce Motion on and in Low Power Mode). After that, U3 to U7.
