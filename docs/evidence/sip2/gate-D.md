# Sip upgrade 02 report · 2026-12-21 · commit on milestone/U7-polish (see `git log -1` after the U7 merge)

## In three lines

U1 to U7 are built and merged one milestone at a time, and `verify.sh full` passes on U7 with the audit at 91 of 91.
The code holds the upgrade rules, per a fresh-context review: screen ids kept, art only from the pack, no new packages, fonts or sounds, no new permissions, nothing new leaves the phone, and every gesture has a button.
Fidelity notes now exist for all 69 screens: 63 fail against the pack image and 6 are accepted deviations. Gates B and C have no owner sign-off. Everything about feel is Unverified until tried on a phone.

## Screens

`scripts/evidence.py --sip2`: **69 ids, 63 Failed, 6 Partially verified.**

Each screen has a note in `fidelity/<id>.md`, written by comparing the light Gallery capture in `fidelity/captures/<id>.png` (simulator, 402 by 874 pt) with the pack image. Under 11.3 a `fail` blocks this Gate.

- **Accepted deviation (6):** S0304, S0305, S0306 (D-54), S0409, S0501, S0702.
- **Fail (63):** every other id. Shared causes, largest first:
  - Settings sub-screens S0703 to S0715: regular weight row labels, missing or single-colour icon tiles, system time pickers and steppers, extra or missing rows, copy.
  - Positions on the scene screens: water level, hero number, wordmark and text blocks sit 20 to 150 pt off the pack.
  - Opaque cards and sheets where the pack draws glass, and sheets that open at a different height.
  - Copy that differs from the pack with no recorded decision.
  - The pour hint is hidden after three pours (4.3), so the Today captures lack it; no deviation id covers this.
  - Art gaps: no light shafts on Reef screens, weak night glow (S0502), short Duo glasses with no coral, no koi art on S0604.
  - Gallery set-up: S0405 and S0408 open as sheets, and S0504 renders at night.
- Each note's Defects line names what to change. The notes are a model's judgement by eye; positions were not measured.

Surfaces 8.3 (U6): built and captured on the Gallery page `surfaces`. The Watch was checked on the Watch simulator. Not checked on a phone.

## Moments M-01 to M-19

- **Built:** M-01 to M-12, M-14 to M-16, M-18 and M-19.
- **Simplified:** M-17. The send ripple is built; the ripple on receive is not.
- **Cut:** M-13 (D-42). Reef has no pan or gyroscope shift; a pan would fight the finger the fish follow.
- **Fallbacks:** one Reduce Motion still and one Low Power still for each moment (`motion/fallbacks.md`).
  - Three Low Power gaps were fixed in U7: the hot-day card shimmer, the Duo ripple, and Plus welcome.
  - The 3 to 6 sequence stills a moment that 11.2 asks for were not captured.

## Measurements (section 10)

Full table in `perf.md`; raw output in `perf/`.

- **Draw time per frame:** p95 0.67 ms on Today and 0.82 ms on Reef, against a 6 ms target. Release build, simulator. Met.
- **Static redraws at rest:** 0. Met.
- **Launch:** 2.632 s before the upgrade and 2.873 s after, up 9.2 percent against a 10 percent limit. Debug builds, simulator. Met with little margin.
- **Idle cost:** the scene pauses on other tabs, in the background and, from U7, under full-screen covers. The flood's bubble layer stops after its burst. Met in code.
- **Log latency:** under 50 ms a write in the unit test. Met.
- **Art memory and frame pacing:** Unverified (phone).
- **Level of detail:** not built. The scene draws at most 12 fish, so the 24 and 40 thresholds never trigger.

## Derived rules awaiting approval

D-33 (Today seabed mapping), D-45 (ghost sharpening), D-61 (the dark values of the plain, hybrid and camera screens), D-64 (the widget water band and the starter fish).

Also D-31 to D-67 as a whole. They were taken under U-13 after Gate A and none is approved yet (`DECISIONS.md` header).

## Sample values in force

In `SipCore/Config.swift`: `lightAdderML` 0, `athleteAdderML` 500, `mildAdderML` 0, `hotAdderML` 200, `goalFloorML` 1,200, `goalCeilingML` 5,000.

`fishDrawCap` 12 is an `[assumed]` value. The pour and flood timings are the spec's `[sample]` values, as built.

## Species on the fallback (art pending)

Mint Wrasse, Coral Puff, Night Tetra, Sea Glass, Reef Ray, Lantern Fish, Amber Goby, Dusk Snapper, Sand Darter, Kelp Pipefish, and the found Sea Turtle. Only the turtle's ghost is drawn.

## Unverified until tested on a phone

- Haptics:
  - the tap thud;
  - the pour ticks;
  - the flood's three beats;
  - the pearl tick.
- Tilt and the frame pacing at 60 and 120 Hz.
- Art memory and energy.
- Real Low Power Mode (the simulator used `-SipLowPower`).
- A real VoiceOver walk.
- Widgets on the Home and Lock Screen, StandBy, the Live Activity and Dynamic Island, the Watch complication on a real face.
- Launch time on a phone.

## Tests before and after

| Suite | Before (3cecb69) | After (U7) |
|---|---|---|
| SipCore (Swift Testing) | 47 | 72 |
| SipTests (unit) | 12 | 26 |
| SipUITests | 11 | 25 |

- No test was deleted or weakened: the diff of `Tests` and `Packages/SipCore/Tests` has insertions only.
- One test is skipped by design: `LaunchMetricTests`, which runs only with `TEST_RUNNER_SIP_LAUNCH_METRIC=1`.
- The `StoreTests` expiry test has been flaky in earlier runs. It passed in this one.

## Open defects and risks

1. **Fidelity.** 63 screens fail against the pack (see Screens). Under 11.3 this blocks Gate D.
2. **Accessibility audit.** It does not pass on every screen (11.4): there are 91 issues, held by the ratchet. Most are the type scale's Dynamic Type flag on `sipText` and known false positives.
3. **Gates B and C.** No owner sign-off is recorded.
4. **U1 verify log.** It is incomplete; U1 is listed as Partially verified.
5. **Missing test.** There is no test for the dial haptic detents (TU2.07).
6. **Contrast sweep coverage.** The probe swept 7 of about 35 scene and sheet ids across lightings (`u7/accessibility.md`).
7. **Never presented.** `LedgerConflictSheet` (77) is never shown anywhere.
8. **Share card units.** The rendered share card ignores ounces.
9. **Privacy policy links.** They point to the placeholder `https://example.com/sip/privacy` (`security.md`).
10. **Medium widget at 100 percent.** The wave can touch the number.
11. **Watch complication.** It has no simulator capture.
12. **Release launch arguments.** `-SipFixture` and `-SipGallery` work in Release builds. A fixture uses an in-memory store.

## Owner steps in order

1. Read this report, then approve or change D-31 to D-67, the derived rules above first.
2. **Gate B:** install from Xcode and try Today on the phone. The list is in `OWNER_TODO.md`; add the U4 and U6 items to the same session.
3. **Gate C:** walk the Gallery in light and dark (`OWNER_TODO.md`, "Gate C").
4. Decide on the fallback species art.
5. Decide how to handle the 63 failing screens: fix them to the pack, or accept some differences as deviations.
6. **Before release:**
   - The drink factors, goal constants and too-much-water limit reviewed by a professional.
   - Real prices.
   - The privacy policy URL.
   - Instruments on a phone.
   - Widgets and the Live Activity tried on a locked phone.
