# Status

## Upgrade 02 (Sip 2.0 look and feel)

Spec: `docs/SIP_UPGRADE_PROMPT_02.md`. Pack: `design/sip2/`. Audit: `docs/UPGRADE_AUDIT.md`. Decisions: `docs/DECISIONS.md`.

### U0 Audit, baseline, spikes: done, stopped at Gate A

| Id | Task | Status | Evidence |
|---|---|---|---|
| TU0.01 | Baseline before changes | Implemented and verified | `docs/evidence/sip2/baseline.txt`: SipCore 47/47, SipTests 11/11, Watch build succeeded. No `verify.sh` exists; parts run by hand. UI audit suite not rerun (known large-text backlog in `HANDOFF.md`). |
| TU0.02 | Code audit and name mapping | Implemented and verified | `docs/UPGRADE_AUDIT.md` |
| TU0.03 | Pack check | Implemented and verified | `scripts/check_pack.py`: 139 files referenced, 0 missing. Figma MCP not connected (needs authentication); the pack was used alone. |
| TU0.04 | Fix prompt status | Blocked | `docs/SIP_FIX_PROMPT_01.md` is not in the repo; audit section 4 lists what can be inferred. |
| TU0.05 | SP-U1 scene budget | Implemented and verified (simulator only) | See Gate A, spike 1 |
| TU0.06 | SP-U2 art route | Implemented and verified | See Gate A, spike 2 |
| TU0.07 | SP-U3 pour and scroll | Implemented and verified (simulator only) | See Gate A, spike 3 |
| TU0.08 | SP-U4 glass legibility | Implemented and verified (simulator only) | See Gate A, spike 4 |
| TU0.09 | Decisions and plan | Implemented and verified | `docs/DECISIONS.md` (D-16 changed, D-17 to D-29), plan below |

### Gate A report

**Spike 1, SP-U1 scene budget.** Throwaway scene: two waves, five blurred shafts, a cached static layer (sky, reef band) and 24 animated layered fish (7 layers each, tail and side fin on their pivots). 30 s scripted run, Debug build, iPhone 17 Pro simulator (`docs/evidence/sip2/spikes/scene-budget-*.txt`, screenshots beside them).

| Variant | Draw p50 | Draw p95 | Draw max | Frame rate | Frames over 25 ms |
|---|---|---|---|---|---|
| Vector art and blur redrawn every frame | 0.98 ms | 1.40 ms | 49.9 ms | 48.4 fps | 172 |
| Art rasterised once per size, shafts cached | 0.40 ms | 0.59 ms | 9.2 ms | 57.6 fps | 2 |

Pass: draw time is far under the 6 ms target, but only with caching, so `ArtStore` must rasterise each layer once per size class and the shafts must be one cached image. The draw time measures command recording, not GPU work; the frame-rate column is the better signal. A first run straight after a cold simulator boot gave 14.5 fps and was discarded. Device frame pacing, memory and thermals are Unverified until the owner runs Instruments on a phone.

**Spike 2, SP-U2 art route.** Route A works: per-layer SVGs in the asset catalog with vector data preserved (`scripts/import_art.py`, 41 image sets). All 16 assets match their 3x references (mean difference 0.0002 to 0.0169, limit 0.02; `art-route.txt`, `blue-tang-compare.png`). The match test is kept as `Tests/ArtRouteTests.swift`. Route B is not needed.

**Spike 3, SP-U3 pour and scroll.** A SwiftUI `LongPressGesture(0.25 s, 10 pt)` followed by a drag, attached as a simultaneous gesture, stopped the content scrolling (the drag test failed twice, with a press-drag and with a swipe). A UIKit long-press recogniser bridged with `UIGestureRecognizerRepresentable` passes all three UI tests: hold pours and logs, a drag scrolls without pouring, and a drag after arming keeps pouring with no scroll (`pour-scroll.txt`). Recommendation: D-28, use the UIKit recogniser.

**Spike 4, SP-U4 glass legibility.** System `glassEffect` tinted per recipe over five pack renders (day, hot day, night, reef day, reef night), 18 capsules each, 13 pt Semibold text (`glass-legibility.md`, sample screenshots beside it).

| Recipe | Text | Tint | Worst contrast over all five scenes | Result |
|---|---|---|---|---|
| `glass.light` | ink | 0.30 | 8.98 | pass |
| `glass.light` | ink | 0.74 (design) | 16.60 | pass |
| `glass.dark` | white | 0.42 (design) | 2.50 | **fail** |
| `glass.dark` | white | 0.60 | 3.91 | fail |
| `glass.dark` | white | 0.80 | 6.98 | pass |

Recommendation: keep `glass.light` at 0.74; raise `glass.dark` to abyss at 0.80 (D-30, proposed). The backgrounds are the pack renders, which include mock text under some capsules; the real check is `contrast_probe.py` over the Gallery in U1.

**What does not fit the real code** (details in the audit):
1. Not a git repository. Branches, commits, merges and hooks (U-11, 2.4) cannot happen. Owner decides: `git init` plus a baseline commit before U1 (recommended), or continue without history.
2. No `verify.sh`, Gallery, `evidence.py`, `.claude/agents`, `SipDesignSystem` or `SipReef` packages. U1 builds the scripts and the Gallery; the design system stays in `App/Sources/DesignSystem`, pure maths goes in `SipCore`.
3. No droplet sound, Sound toggle or haptics service. D-26 is proposed as deferred; D-29 makes `SipHaptics` follow the system setting only.
4. The fix prompt is missing, so F-04 to F-06 cannot be checked.
5. Species ids are camelCase in the engine and kebab-case in the art; a registry maps them.

**Derived rules applied and awaiting approval:** none yet (U0 builds no screens).

**Effects cut or simplified for budget:** none cut. Caching is required (spike 1).

**Needs a real phone:** frame pacing at 60 and 120 Hz, art memory, thermals, the feel of hold-to-pour.

**Throwaway code to delete in U1:** `App/Sources/Spikes/U0Spikes.swift`, `UITests/PourScrollSpikeTests.swift`, the `-SipSpike` branch in `App/Sources/SipApp.swift`, `scripts/glass_probe.py` (superseded by `contrast_probe.py`).

**Owner decisions needed at Gate A:**
1. Git: initialise a repository and make a baseline commit before U1?
2. Confirm D-16 (changed) and D-17 to D-29, in particular D-22 route A, D-24 the dark rule, D-26 sound deferred, and D-28 the UIKit pour gesture.
3. Approve `glass.dark` at 0.80 tint (D-30).
4. Supply `docs/SIP_FIX_PROMPT_01.md`, or close F-04 to F-06.

### U1 Design system 2.0 and scene engine

Branch `milestone/U1-design-system`. Gate A approvals recorded in `DECISIONS.md` (all approved; F-04 to F-06 closed).

| Id | Task | Status | Evidence |
|---|---|---|---|
| TU1.01 | Tokens, type roles, radii, sizes, glass recipes, contrast test | Implemented and verified | `Tests/TokenContrastTests.swift`: every text and background pair passes in light, dark and Increase Contrast. Dark `danger` changed from #FF6F80 to #E0334E (white on it measured 2.68:1). |
| TU1.02 | Components of 5.5 | Implemented, partially verified | Restyled in place: buttons, chips, rows, stat card, toast. New in `SceneComponents.swift`: icon tile, hero number and label, pace chip, goal line, quick add, glass card and chip, preset, list card, water column, mini water, live glass, volume dial, sheet scaffold. Seen on the Gallery `components` and `glass` pages; not yet used by screens (U2 onwards). |
| TU1.03 | ArtStore, registry, fallback | Implemented and verified | `Tests/ArtRegistryTests.swift`, `Tests/ArtRouteTests.swift`. Registry generated from the manifest by `scripts/import_art.py`. |
| TU1.04 | SceneLayout, SceneLighting, LightingClock | Implemented and verified | `Packages/SipCore/Tests/SipCoreTests/SceneTests.swift` (vectors, pinning, other sizes, bands, blends, override, interpolation bounds). |
| TU1.05 | ReefWorld | Implemented and verified | `ReefFlockTests` (SipCore: determinism across frame pacing, pause, bounds, build from state) and `Tests/SceneEngineTests.swift` (pause reasons, Reduce Motion, rebuild, fixed time). |
| TU1.06 | SceneView | Implemented, partially verified | Gallery stills of day and night at surface and garden (`docs/evidence/sip2/u1/scene-day-night-surface-garden.png`). Budget: p95 0.98 ms, 0 static redraws at rest over 30 s, Debug simulator (`u1/scene-budget.txt`). Release-build run and phone frame pacing not done. |
| TU1.07 | Four tabs, search in Insights, pushed screens hide the bar | Implemented and verified (simulator) | `UITests/TabBarTests.swift`: four tabs and no search, pull down in Insights shows search, push hides and pop shows the bar. |
| TU1.08 | Contrast probe and text box export | Implemented and verified | `scripts/contrast_probe.py`, `UITests/TextBoxExportTests.swift` (D-32). Run: 69 boxes pass, 7 fail (`u1/contrast/probe.md`): six on the old Reef chrome (level chip, fish line, next-visitor line; Reef is rebuilt in U3) and one probe artifact (a combined card box). |
| TU1.09 | Gallery and evidence | Implemented and verified | `App/Sources/Gallery/`: an entry for each of the 69 ids (catalog test in `SceneEngineTests`), eight entries marked pending until their state is built; pages scene, lightings, themes, components, colour, type, glass, pinning, budget. `scripts/evidence.py --sip2` writes `docs/evidence/sip2/SCREENS.md` (69 Incomplete). `scripts/verify.sh quick|full`. |

**U1 verify full: partially verified** 2026-12-21. Reported at the time: SipCore 63, SipTests 22, Watch build, UI tests, audit ratchet 127 of 130. The saved log (`u1/verify-full.log`) shows only the pack check and evidence output, with no step markers, audit count or final line, so the rest is not backed by the file. Every later milestone's log is complete, and U7's full run passes all steps. Audit regressions found and fixed on the way (D-36); ratchet D-35.

Not in U1, by the exit rule: the old vessel and reef renderer still drive Today and Reef; only the tab bar changes for users.

### Plan for U1 to U7

| Milestone | Scope | Gate |
|---|---|---|
| U1 | Tokens and components (5.1–5.5), route-A `ArtStore` and species registry, `SceneLayout`/`LightingClock` in SipCore with tests, `ReefWorld`, `SceneView`, four-tab bar with search in Insights, `verify.sh`, `evidence.py --sip2`, `contrast_probe.py`, Gallery; delete the U0 spikes | none |
| U2 | Today S0201–S0210, log and edit sheets S0301–S0302, hold to pour, goal flood; retire `VesselView` on Today | **Gate B** (owner tries it on a phone) |
| U3 | Reef S0501–S0507; retire `ReefScene`/`ReefArt` | none |
| U4 | Onboarding, Plus, Duo, stories, capture, care sheets | none |
| U5 | Plain tier S0401–S0410, S0701–S0715, old 41 and 77, dark appearance | **Gate C** |
| U6 | Widgets, Live Activity, controls, Watch | none |
| U7 | Fallbacks, performance, accessibility, cleanup, security, review | **Gate D** |

U2 Today verify full: passed 2026-12-21 (audit 121, limit lowered to 121). Evidence in docs/evidence/sip2/u2/. Gate B (phone feel) is open in OWNER_TODO.md.
U3 Reef verify full: passed 2026-12-21 (audit 106, limit lowered to 106). Evidence in docs/evidence/sip2/u3/. Reef budget p95 1.18 ms (Debug, simulator).
U4 Onboarding, Plus, Duo, stories, capture, care sheets verify full: passed 2026-12-21 (audit 114, limit 114 under D-56; audit on held scenes, D-57). Evidence in docs/evidence/sip2/u4/. TU5.03 must bring the audit limit to 98 or lower. Phone checks for U4 are in OWNER_TODO.md.
U5 Plain tier verify full: passed 2026-12-21 (audit 92, limit lowered from 114 to 92). Insights, Day, Month, Forecast, Search, You, Settings and its 14 screens, old 41 and 77, dark on plain and hybrid screens, copy audit. Evidence in docs/evidence/sip2/u5/. **Gate C** report and owner steps are in OWNER_TODO.md. Phone feel of M-16 is Unverified.
U6 Surfaces verify full: passed 2026-12-21 (audit 91, limit lowered from 92 to 91). Widgets small water, small reef, medium (+250, +500, Tea), StandBy, Lock Screen circular and rectangular, Live Activity, Dynamic Island, notification actions, Pour control and the Watch app and complication on MiniWater (D-64 to D-67). Evidence in docs/evidence/sip2/u6/ (Gallery page `surfaces`, Watch at 1,450 of 2,500 ml). Unverified on a phone: widget memory, Island, Live Activity and the complication on a real face.

### U7 Polish and proof: stopped at Gate D

| Task | What | Status | Evidence |
|---|---|---|---|
| TU7.01 | Fallbacks M-01 to M-19 | Implemented and verified (simulator) | `motion/fallbacks.md`, 38 stills. Low Power gaps fixed for M-12, M-17, M-19. Real Low Power Mode Unverified |
| TU7.02 | Performance | Partially verified | `perf.md` and `perf/`. Draw time, static cache, launch and idle cost met on the simulator; the phone rows are Unverified |
| TU7.03 | Accessibility | Partially verified | `u7/accessibility.md`. Fixed: log sheet contrast, Insights and You at AXXXL, Reef chips in VoiceOver. The sweep covers 7 scene ids; no real VoiceOver |
| TU7.04 | Dead code and assets | Implemented and verified | `cleanup.md`. VesselView, drawCoral, widget ReefArt and 3 tokens removed; 35,736 to 35,720 KB |
| TU7.05 | Security and privacy | Implemented and verified (code review) | `security.md`. Three checks pass; `-SipClock` limited to fixtures |
| TU7.06 | Whole-upgrade review | Implemented | Findings applied: hooks (`.githooks/commit-msg`, `scripts/check-attribution.sh`), the flood burst stops, the docs corrected. Open items are in Gate D |

**Gate D report: `docs/evidence/sip2/gate-D.md`.** The first fidelity notes, on 2026-12-21, gave 63 fails and 6 accepted deviations.

### U7c Fidelity fixes

| Task | What | Status | Evidence |
|---|---|---|---|
| TU7c.A to G | The 63 failing screens changed to the pack, in seven groups | Implemented; Partially verified (simulator, by eye) | `fidelity/`: 1 match, 68 accepted deviations, 0 fail. D-70 to D-104, awaiting approval |
| TU7c.H | Whole-branch review and its fixes | Implemented | D-105 to D-111: undo toast, heat wording, dark Duo percent, tap targets, large text on Today and the species screen, over-goal label |

U7c verify full: passed 2026-12-22 on `7b566c4` (audit 70, limit 91).

### U7d Review fixes and known gaps

| Task | What | Status | Evidence |
|---|---|---|---|
| TU7d.H | Scan bottle, Point at a drink and Ask Sip to the pack | Implemented; Partially verified (simulator). No camera feed tried | D-120, D-121, `CaptureTests` |
| TU7d.J | Energy sheet, one yearly total in the unit setting, widget water range | Implemented and verified (simulator, by eye) | D-115 to D-117 |
| TU7d.K | Launch arguments out of Release, dial detent test | Implemented and verified (simulator) | D-118, `VolumeDialTests` |
| TU7d.L, M | Dark Mode on scenes and the largest text size on every screen | Implemented; Partially verified (simulator, by eye) | D-112 to D-114 |
| TU7d | Watch undo reaches the iPhone; early Watch drinks are kept | Implemented; merge tested, no real Watch tried | D-119, `WatchLinkTests` |
| TU7e | Watch, widget, Siri and control drinks reach Apple Health; the write switch is obeyed | Implemented and verified (simulator, real Health store); no real Watch or locked phone tried | D-122, D-123, `HealthTests`, `HealthAccessTests` |
| TU7e | "Watch and iPhone differ" (77) appears | Implemented; Partially verified (unit test, sheet by eye); no real Watch tried | D-124, `WatchLinkTests` |
| TU7e | Largest text on the smallest widgets, StandBy, the day list and short screens | Implemented and verified (simulator, by eye) | D-125, `WidgetSizeTests` |
| TU7e | Blue selected tab in Dark Mode by day | Blocked by iOS 26; the tab stays black | D-126 |
| TU7e | Every audit warning looked at; red words, Duo amount and clipped titles fixed; full verify | Implemented and verified (simulator); full verify passed on 59ad429 | D-127, D-128, `gate-D.md` defect 2 |
| TU7f | Every control reviewed; the ones that did nothing work now or are gone; planned run, two-file export, own units | Implemented; Partially verified (unit tests, screens by eye on the simulator); no notification was seen arriving | D-129 to D-133, D-136 |
| TU7f | The Watch follows the iPhone: goal, unit, day start, removals; drinks away from the iPhone count at once | Implemented and verified (paired simulators); no real Watch tried | D-134, `WatchLinkTests`, `gate-D.md` defect 14 |
| TU7f | Duo: accept an invite, stop sharing, take back the shared day, show splashes | Implemented; the CloudKit part Unverified (needs two iCloud accounts) | D-135, `DuoTests` |

U7d verify full: passed 2026-12-22 on `f116a3e` (audit 85, limit lowered from 91 to 85). The first run failed on the audit (109); part-height sheets were audited without being pulled up, see "Tests before and after" in gate-D.md. After the pass only this line changed.

U7f verify full: passed 2026-12-22 on `91e6e84`, from a fresh install (81 core tests, 51 app tests, 20 UI tests of which the launch metric is skipped by design, audit 81, limit 85). The first run, on `8f6aec7`, failed: StoreKitTest gives no products to the first test process after an install, on the earlier `main` too, and three Health tests were skipped because access read as not determined, on an overloaded Mac; the cause of that was not found and it did not happen again. The check now wakes StoreKitTest first and fails on a skipped Health test. After the pass only documents changed.
