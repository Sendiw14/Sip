# Decisions

D-01 to D-15 are in `docs/MASTER_PROMPT.md` (section 3 table). This file holds the decisions added by
`docs/SIP_UPGRADE_PROMPT_02.md` (Upgrade 02). Every row below is proposed; the owner confirms or changes
each one at Gate A. Status: **all approved by the owner at Gate A, 2026-12-21** ("approve all").
F-04 to F-06 of the fix prompt are treated as closed: the owner did not supply `docs/SIP_FIX_PROMPT_01.md`.

| Id | Decision | Default taken | Source | Evidence or note |
|---|---|---|---|---|
| D-16 (changed) | Search | Remove the search tab; `.searchable` on the Insights root, pull to reveal, scope drinks and notes; links and intents that opened search open Insights with search active | Owner instruction via prompt 4.4 | Supersedes master D-16 ("keep as drawn"). The search tab is still in the code today (`RootView.swift:76`). |
| D-17 | One world | Today and Reef render one shared `ReefWorld` | Prompt 4.1 | |
| D-18 | Light follows the clock | Scene lit by local time (dawn 05:30–07:30, day to 17:30, dusk to 19:30 `[sample]`); Appearance Light holds day, Dark holds night, Auto follows the clock. Sunrise and sunset from WeatherKit only if already fetched; never request location for this | Prompt 4.2 | Personal (free) signing has no WeatherKit, so the clock bands are what a personal build uses. |
| D-19 | Hold to pour | New way to call the existing log use case; quick add and log sheet stay | Prompt 4.3 | SP-U3: built on a UIKit long-press recogniser (`UIGestureRecognizerRepresentable`), not a SwiftUI `LongPressGesture`; see D-28. |
| D-20 | Tab bar | Native `TabView`, four tabs Today, Insights, Reef, You; minimise on scroll on Today and Reef; pushed screens hide the bar; soft bottom edge | Prompt 4.5 | Symbols `drop.fill`, `chart.bar.fill`, `fish.fill`, `person.fill` are already in use and resolve on iOS 26. |
| D-21 | Old vessel retired | Delete `VesselView` and `ReefScene`/`ReefArt` once their replacements pass | Prompt 4.6 | Users listed in `UPGRADE_AUDIT.md`. |
| D-22 | Art pipeline | **Route A**: per-layer SVGs in the asset catalog with vector data preserved (`scripts/import_art.py`), rasterised once per size by `ArtStore`, drawn as bitmaps in `Canvas` | Prompt 4.7, SP-U2 | All 16 assets match their 3x references: mean difference 0.0002 to 0.0169 against a 0.02 limit (`docs/evidence/sip2/spikes/art-route.txt`, `blue-tang-compare.png`). Route B not needed. Note: drawing the vector images directly every frame cost 48 fps and 172 long frames in SP-U1; rasterising once gave 57.6 fps and 2. |
| D-23 | Species without art | Four species plus the turtle ghost use 2.0 art; the other eleven keep a paper-cut restyle of the current renderer; a registry maps `blueTang`→`blue-tang` etc. | Prompt 4.8 | Ids differ in case style; registry required. |
| D-24 | Dark plain screens | Keep the existing dark values; new tokens get the 9.3 sample values | Prompt 4.9 | |
| D-25 | Paywall wording from StoreKit | Trial line and button text from the product's introductory offer | Prompt 4.10 | |
| D-26 | Sound | **Proposed change: defer.** The prompt assumes a built droplet sound and Sound toggle; neither exists (only the text "Sound: Droplet · Haptic: soft tap" in Reminders). Adding sound is new behaviour; recommend owner approval first, or cut as D-26 allows | Prompt 4.11, audit | |
| D-27 | Tap ripple | Kept for quick-add taps | Prompt 4.12 | |
| D-28 | Pour gesture technology | `UILongPressGestureRecognizer` (0.25 s, 10 pt allowable movement) bridged with `UIGestureRecognizerRepresentable` | SP-U3 | With SwiftUI `LongPressGesture(0.25, 10).sequenced(before: DragGesture(0))` as a simultaneous gesture, a plain drag on the water did not scroll in two UI-test attempts. With the UIKit recogniser all three cases pass (`docs/evidence/sip2/spikes/pour-scroll.txt`). |
| D-29 | Haptics service | `SipHaptics` wraps `sensoryFeedback` and Core Haptics and honours the system setting only, since no in-app haptics toggle exists | Audit | An in-app toggle would be new behaviour; listed for approval. |
| D-30 | `glass.dark` tint | Abyss at 0.80 instead of the design's 0.42 | SP-U4 | White 13 pt text on the design tint measured 2.50:1 at worst; 0.60 gave 3.91:1; 0.80 gave 6.98:1 or better over all five lightings (`docs/evidence/sip2/spikes/glass-legibility.md`). `glass.light` at 0.74 measured 16.6:1 or better and stays. |
