# Sip upgrade 02 report · 2026-12-22 · after U7c and U7d, the fidelity fixes and their review (see `git log -1` on main)

## In three lines

U1 to U7 and the U7c fidelity fixes are built and merged one milestone at a time. The last `verify.sh full` result is in `docs/STATUS.md`.
The code holds the upgrade rules, per a fresh-context review: screen ids kept, art only from the pack, no new packages, fonts or sounds, no new permissions, nothing new leaves the phone, and every gesture has a button.
The 63 screens that failed against the pack were changed. The notes now read 1 match and 68 accepted deviations, with no fail; those acceptances rest on decisions the owner has not approved yet. Gates B and C have no owner sign-off. Everything about feel is Unverified until tried on a phone.

## Screens

`scripts/evidence.py --sip2`: **69 ids, 69 Partially verified.** None is Verified: that needs the owner's own check.

Each screen has a note in `fidelity/<id>.md`, written by comparing the light Gallery capture in `fidelity/captures/<id>.png` (simulator, 402 by 874 pt) with the pack image. The first pass, on 2026-12-21, gave 63 fails. U7c changed those screens. After U7d all 69 were captured again from the verified build.

- **Match (1):** S0203.
- **Accepted deviation (68):** every other id. "Accepted" is the builder's judgement under U-13, not the owner's. Each note names its DD or D id.
- **Largest remaining differences from the pack, for the owner to look at first:**
  - S0304, S0305, S0306 and S0409 follow the pack since U7d (D-115, D-120, D-121). On the simulator the two camera screens show no real picture.
  - S0601 to S0607, S0702 and S0706 to S0712 carry extra rows or real values the pack does not draw (D-101 to D-103).
  - Glass cards are more opaque than the pack, for text contrast.
- The notes are a model's judgement by eye. Most positions were not measured.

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

From U7c, the ones that change behaviour: D-79 with D-105 (undo toast), D-86 (weekly recap and forecast open as full-screen covers), D-90 (the Reef swim hint shows on every swim), D-100 (the own-goal ring moved to a sheet), D-106 (heat is claimed only when it raised the goal).

Also D-31 to D-136 as a whole. They were taken under U-13 after Gate A and none is approved yet (`DECISIONS.md` header).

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

| Suite | Before (3cecb69) | After (U7e) |
|---|---|---|
| SipCore (Swift Testing) | 47 | 74 |
| SipTests (unit) | 12 | 37 |
| SipUITests | 11 | 30 |

- No test was deleted. Two were changed in U7d:
  - The mint text pair in `TokenContrastTests` is measured on the card, not on fixed white: 5.3:1 in light, 7.2:1 in dark. Dark mint text is drawn only on the dark card (D-113).
  - The audit pulls all seven part-height sheets to full height for the text checks (D-111), and looks for text VoiceOver cannot reach at full height only, since the dimmed page behind a sheet is hidden on purpose.
- The tests that write to the real Health store are no longer skipped: `HealthAccessTests` allows Health on the simulator first, through Sip's own screen and the system sheet (TU7e).
- One test is skipped by design: `LaunchMetricTests`, which runs only with `TEST_RUNNER_SIP_LAUNCH_METRIC=1`.
- The `StoreTests` expiry test has been flaky in earlier runs. It passed in this one.

## Open defects and risks

1. **Fidelity.** No note says fail, but 68 screens rest on deviations the owner has not approved (see Screens).
2. **Accessibility audit.** It does not report zero (11.4): there are 81 issues in the U7f run (83 in U7e, whose breakdown follows), held by the ratchet (limit 85). U7e checked them:
   - Contrast (37). Every one was measured on its own pixels (`TEST_RUNNER_MEASURE_DIR`). 35 read 4.6:1 or better. "Save check-in" reads 2.1:1 because the button is disabled, which the contrast rule exempts. "Stop sharing with Maya" lies under the home bar in the picture; its colour is 5.5:1. The measuring found three real faults, now fixed (D-127).
   - Dynamic Type (35). Each text was compared at the default and at the largest standard size (`TEST_RUNNER_MEASURE_SIZE`). Of the 35 flagged in U7d, 28 grow. The other 7 were not proven by measuring: 4 are rows and headers with a minimum height, 3 are links and notes the list does not report. All 7 use scaling fonts in the code; read again in U7f, all are false alarms. The two buttons new on screen 77 were seen growing.
   - Hidden text (2). By design: the weekday letters and coming days on Month, and the axis of the Forecast chart, which VoiceOver reads as one sentence.
   - Clipped text (9). One was real: the empty Ask Sip field cut its prompt at the largest sizes; it is shorter there since U7f. The search field shows "Drinks and notes" whole at the largest size (seen). The other flags are false alarms by reading the code.
3. **Gates B and C.** No owner sign-off is recorded.
4. **U1 verify log.** It is incomplete; U1 is listed as Partially verified.
5. **Dial haptics.** Closed in U7d: `Tests/VolumeDialTests.swift` counts one step for each 10 ml detent. The real haptic is Unverified until tried on a phone.
6. **Contrast sweep coverage.** The probe swept 7 of about 35 scene and sheet ids across lightings (`u7/accessibility.md`).
7. **Watch and iPhone differ (77).** Closed in U7e (D-124): the Watch sends its list, and the sheet asks about drinks this iPhone has never seen. The choice of drinks is unit tested; between a real Watch and iPhone it is Unverified.
8. **Share card units.** Closed in U7d (D-116).
9. **Privacy policy links.** They point to the placeholder `https://example.com/sip/privacy` (`security.md`).
10. **Medium widget at 100 percent.** Closed in U7d for standard text (D-117). The largest standard text size on the smallest widgets (321 by 148 pt, and 148 by 148 pt for StandBy) is closed in U7e (D-125); `WidgetSizeTests` attaches the pictures.
11. **Watch complication.** It has no simulator capture.
12. **Release launch arguments.** Closed in U7d (D-118). The Gallery code still ships in the binary, but nothing opens it.
13. **Apple Health.** Closed in U7e (D-122): every drink is written, whoever logged it, and the write switch is obeyed. Tested against the simulator's Health store, the widget's button included. A drink logged while Sip is not running goes in when Sip next runs. Locked-phone retries and a real Watch are Unverified.
14. **Watch on real devices.** Undo and early drinks are fixed in code and tested on the merge (D-119), but no real Watch and iPhone pair was used. In U7f a paired iPhone and Watch simulator agreed after: a goal set on the iPhone, a drink on the Watch, a drink on the iPhone, a drink and its undo on the Watch with Sip closed on the iPhone, a Watch drink deleted on the iPhone, and a change to ounces (D-134).
15. **Duo.** Two iCloud accounts and a signed build are needed to try it (SP-5). U7f found by reading that an invite could not be accepted, a partner was not told of a splash and Stop sharing removed the partner only here; all are written new (D-135) and none has run against iCloud.
16. **Known limits left.** A deletion on a second iPhone, and an edit made while the Health switch is off, are not corrected in Health. The complication follows only after the Watch app has run. A friend joins by link, so the circle size limit holds only on the Invite button. A drink re-typed in a build before U7f keeps its old blue tile until a colour is picked.
15. **667 pt screens.** Closed in U7e (D-125): the undo message is whole at every text size, looked at on an iPhone SE simulator.
16. **Selected tab in Dark Mode by day.** It stays black, not blue; iOS 26 ignores the tint there (D-126).

## Owner steps in order

1. Read this report, then approve or change D-31 to D-136, the derived rules above first.
2. **Gate B:** install from Xcode and try Today on the phone. The list is in `OWNER_TODO.md`; add the U4 and U6 items to the same session.
3. **Gate C:** walk the Gallery in light and dark (`OWNER_TODO.md`, "Gate C").
4. Decide on the fallback species art.
5. Look at the 68 accepted deviations (`SCREENS.md` and the notes) and say which ones should change.
6. **Before release:**
   - The drink factors, goal constants and too-much-water limit reviewed by a professional.
   - Real prices.
   - The privacy policy URL.
   - Instruments on a phone.
   - Widgets and the Live Activity tried on a locked phone.
