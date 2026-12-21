# Owner to-do

Device checks and decisions only the owner can make (upgrade prompt section 15). Updated at each Gate.

## Open now

| When | Step | Status |
|---|---|---|
| Any time | Decide the art for the ten fallback species and the found Sea Turtle (list below; the prompt says eleven, the reef engine has ten without art): have them drawn in the Sip 2.0 style and delivered as SVG sets in the format of Appendix B, or ship with the fallback. A new set needs a manifest entry and `python3 -I scripts/import_art.py`, no code change. | Open |
| Gate B | Look at the derived dawn and dusk sky and the two derived reef themes in the Gallery: launch with `-SipFixture figmaDay -SipGallery lightings` and `-SipGallery themes`. | Open (shown from U1) |
| Gate C | Walk the Gallery in light and dark and approve the derived rules (section "Gate C" below). | Open |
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

## Gate C: plain tier, dark appearance (U5)

U5 is done on `milestone/U5-plain-tier` and merged into main with `--no-ff`. Nothing is pushed. Verify full: see the STATUS line for U5.

### What to check (owner)

1. Walk every screen in the Gallery in light and in dark. Launch each id with `-SipFixture <id> -SipSceneTime 4` and switch the simulator or phone appearance. Evidence for U5 is in `docs/evidence/sip2/u5/`, and dark renders are in `docs/evidence/sip2/u5/dark/`.
2. Approve or change the derived rules listed below.
3. Try on a phone: the Insights columns filling and the average rolling (M-16); Settings rows and toggles; the You banner; Duo, Invite and Challenges in dark.

### All 69 ids

"Built in" is the milestone whose evidence folder holds the light render. Dark renders exist for every id from the U5 walk. The ones saved as evidence are in u5/dark; the rest are on the Gallery walk.

| Id | Screen | Built in | Light | Dark |
|---|---|---|---|---|
| S0101 | splash | U4 | yes | Gallery walk |
| S0102 | welcome | U4 | yes | Gallery walk |
| S0103 | onboarding 1 daily goal | U4 | yes | Gallery walk |
| S0104 | onboarding 2 permissions | U4 | yes | Gallery walk |
| S0105 | sheet connect apple health | U4 | yes | Gallery walk |
| S0106 | onboarding 3 icloud sync | U4 | yes | Gallery walk |
| S0107 | onboarding 4 plan ready | U4 | yes | Gallery walk |
| S0201 | today morning 0 percent | U2 | yes | Gallery walk |
| S0202 | today 58 percent late morning | U1, U2 | yes | Gallery walk |
| S0203 | today pouring hold | U2 | yes | Gallery walk |
| S0204 | today just logged | U2 | toast over S0203 | Gallery walk |
| S0205 | goal reached flood | U2 | yes | Gallery walk |
| S0206 | today scrolled dive | U2 | yes | Gallery walk |
| S0207 | today night | U1, U2 | yes | Gallery walk |
| S0208 | today hot day | U2 | yes | Gallery walk |
| S0209 | today after a light day | U2 | yes | Gallery walk |
| S0210 | today offline | U2 | yes | Gallery walk |
| S0301 | log a drink sheet | U2 | yes | Gallery walk |
| S0302 | sheet edit a drink | U2 | yes | Gallery walk |
| S0303 | tilt to pour | U4 | yes | Gallery walk |
| S0304 | scan bottle | U4 | yes | Gallery walk |
| S0305 | point at a drink | U4 | yes | Gallery walk |
| S0306 | sheet ask sip | U4 | yes | Gallery walk |
| S0307 | run mode | U4 | yes | Gallery walk |
| S0401 | insights week | U5 | yes | Gallery walk |
| S0402 | insights first day | U5 | yes | Gallery walk |
| S0403 | day | U5 | yes | Gallery walk |
| S0404 | month | U5 | yes | Gallery walk |
| S0405 | weekly recap | U4 | yes | Gallery walk |
| S0406 | your year | U4 | yes | Gallery walk |
| S0407 | year in the reef | U3, U4 | yes | Gallery walk |
| S0408 | thirst forecast | U5 | yes | u5/dark |
| S0409 | sheet energy check in | U4 | yes | Gallery walk |
| S0410 | search | U5 | yes | Gallery walk |
| S0501 | reef lagoon level 4 | U1, U2, U3 | yes | Gallery walk |
| S0502 | reef night | U1, U2, U3 | yes | Gallery walk |
| S0503 | reef swim no chrome | U3 | yes | Gallery walk |
| S0504 | reef first day | U3 | yes | Gallery walk |
| S0505 | reefdex | U3 | yes | Gallery walk |
| S0506 | species blue tang | U3 | yes | Gallery walk |
| S0507 | reef themes | U3 | yes | Gallery walk |
| S0601 | duo you and maya | U4, U5 | yes | u5/dark |
| S0602 | duo empty | U4 | yes | Gallery walk |
| S0603 | duo invite | U4, U5 | yes | u5/dark |
| S0604 | duo challenges | U4, U5 | yes | u5/dark |
| S0605 | duo offline | U4 | yes | Gallery walk |
| S0606 | sheet maya splashed you | U5 (Gallery) | yes | Gallery walk |
| S0607 | pearls | U4 | yes | Gallery walk |
| S0701 | you | U5 | yes | Gallery walk |
| S0702 | settings | U5 | yes | u5/dark |
| S0703 | goal and body | U5 | yes | Gallery walk |
| S0704 | how your goal works | U5 | yes | Gallery walk |
| S0705 | how drinks count | U5 | yes | Gallery walk |
| S0706 | reminders | U5 | yes | Gallery walk |
| S0707 | nudge limits | U5 | yes | Gallery walk |
| S0708 | rhythm | U5 | yes | Gallery walk |
| S0709 | drinks and cups | U5 | yes | Gallery walk |
| S0710 | edit drink | U5 | yes | Gallery walk |
| S0711 | units | U5 | yes | Gallery walk |
| S0712 | shortcuts and siri | U5 | yes | Gallery walk |
| S0713 | privacy and data | U5 | yes | Gallery walk |
| S0714 | privacy at a glance | U5 | yes | Gallery walk |
| S0715 | help and feedback | U5 | yes | Gallery walk |
| S0801 | sip plus paywall | U4 | yes | Gallery walk |
| S0802 | plus welcome | U3, U4 | yes | Gallery walk |
| S0803 | share streak card | U4 | yes | Gallery walk |
| S0901 | sheet streak at risk | U4 | yes | Gallery walk |
| S0902 | sheet too much water | U4 | yes | Gallery walk |
| S0903 | sheet delete everything | U4 | yes | Gallery walk |

S0204 (Today, just logged) is a toast over S0203; it has no separate evidence file. S0903 (delete sheet) opens from Privacy and data.

### Section 8.4

| Old screen | Status |
|---|---|
| 41 Smart bottle | List template, layout unchanged, debug only (`u5/41-smart-bottle.png`). |
| 77 Watch and iPhone differ | List template in code. Not presented anywhere in the app (merge is a union by id), so there is no capture (D-62). |
| 63 Log a drink, dark | Dark render of S0301 (`u5/dark/63-S0301-dark.png`). |
| 64 Insights, dark | Dark render of S0401 (`u5/dark/64-S0401-dark.png`). |
| 66 You, dark | Dark render of S0701 (`u5/dark/66-S0701-dark.png`). |
| 67 Day, dark | Dark render of S0403 (`u5/dark/67-S0403-dark.png`). |
| 68 Help, dark | Dark render of S0715 (`u5/dark/68-S0715-dark.png`). |

### Species on the fallback

Unchanged from the list above: Mint Wrasse, Coral Puff, Night Tetra, Sea Glass, Reef Ray, Lantern Fish, Amber Goby, Dusk Snapper, Sand Darter, Kelp Pipefish, and the found Sea Turtle.

### `[derived]` rules awaiting approval

| Rule | Where | Decision |
|---|---|---|
| ND-01 Today near the goal: the number pins under the date | 6.3 | D-33 and U2 |
| ND-02 Dawn and dusk sky blend | 6.4 | U1 Gallery `lightings` |
| ND-03 Dark plain screens: existing dark tokens; the list page is #F4F8FD in light and the dark page in dark | 9.3 | D-60, D-61 |
| ND-03 Dark hybrid sky: #14305E to #0B1220; sky secondary text #A6B0C0 | 9.3 | D-61 |
| ND-04 Large text: Today as a column | 9.4 | U2 |
| ND-06 Kelp forest and Lagoon themes | 6.4 | U1 Gallery `themes` |

### Cut or simplified

- M-16 scrub on the Insights columns: cut because a drag on them blocked page scroll (D-58). Values stay available to VoiceOver and on the Day screen.
- Month heat-map key: not drawn (S0404 has none).
- The forecast "No workout yet" row and the Month "Weekends run lower" card: the engines have no source for them (D-58).
- Audit "Dynamic Type partially unsupported" on sipText rows: they scale through ScaledMetric, but the audit counts them (D-60).

### Needs a real phone (Unverified)

- M-16 motion: the columns fill, the charts draw in and the numbers roll. The feel is Unverified (U-10).
- The You banner as a held frame: memory and first draw on a phone.
- Dark appearance on an OLED screen, especially the night sky behind Duo.
