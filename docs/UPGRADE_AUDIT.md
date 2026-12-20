# Upgrade 02 audit (U0)

Written 2026-12-21 for `docs/SIP_UPGRADE_PROMPT_02.md`. Evidence lives in `docs/evidence/sip2/`.

## 1. What the repo really is

| Item the prompt assumes | Real state | Mapping or consequence |
|---|---|---|
| Git repo, `main`, milestone branches, hooks (U-11, 2.4) | **Not a git repository.** No hooks. | Nothing can be branched, committed or merged. Owner decision at Gate A: run `git init` and make a baseline commit, or keep working without history. |
| `scripts/verify.sh quick/full` | Does not exist. `scripts/` held only `gen_icons.swift`. | Baseline ran its parts by hand (`docs/evidence/sip2/baseline.txt`). U1 adds `scripts/verify.sh` (SipCore tests, SipTests, Watch build, UI audits in `full`). |
| `.claude/agents/` (orchestrator, motion-engineer, …) | Does not exist. | Work is done in this session; no named subagents. |
| `docs/STATUS.md`, `docs/DECISIONS.md`, `docs/OWNER_TODO.md`, `docs/ASSETS.md` | Do not exist. Only `HANDOFF.md` and `MASTER_PROMPT.md`. | Created in U0 (`STATUS.md`, `DECISIONS.md`). `OWNER_TODO.md` and `ASSETS.md` come in U1. |
| `docs/SIP_FIX_PROMPT_01.md` with F-01 to F-06 | Not in the repo. | TU0.04 cannot read the F items. Section 4 gives what can be inferred from the upgrade prompt. |
| Packages `SipDesignSystem`, `SipReef` | Only `Packages/SipCore` (engines, models). Design system is `App/Sources/DesignSystem/`, reef views are `App/Sources/Reef/`. | Design-system work goes in `App/Sources/DesignSystem/`. Pure maths (`SceneLayout`, `LightingClock`, pour model) goes in `SipCore` so it is unit tested without a view. The scene engine goes in `App/Sources/Reef/Scene/`. |
| Gallery with `-SipFixture <id>` | No Gallery. Fixtures exist: `-SipFixture figmaDay/fresh/heatDay/lightDay/safety/newUser`, `-SipClock`, `-SipPlus`, `-SipOffline`, `-SipOpen <moment or link>` (`App/Sources/SipApp.swift`, `LaunchOptions`). Screenshots come from `UITests/AccessibilityAuditTests.testScreenshots*`. | Gallery = fixture ids plus a screenshot UI test per id, driven by `design/sip2/screens.json`. |
| `scripts/evidence.py` | Does not exist. | U1 writes it with the `--sip2` mode. |
| `SipHaptics` service honouring an in-app toggle | No service and no toggle. Haptics are inline `.sensoryFeedback` (`RootView.swift:79`, `Logging.swift:132`, `LoggingExtras.swift:68`, `GoalReachedView.swift:56`). | U1 adds `SipHaptics` over `sensoryFeedback`/Core Haptics; it can only honour the system setting until an in-app toggle exists (a behaviour change, so listed for approval). |
| Droplet sound, Sound toggle, `scripts/gen_droplet.py` | **None exist.** Reminders shows the text "Sound: Droplet · Haptic: soft tap" only (`YouView.swift:324`). | D-26 assumes a built sound. Adding a droplet and a pour sound plus a toggle is new behaviour. Recommendation: defer sound until the owner approves it (it is also the first thing D-26 cuts). |
| `VesselView` | Exists: `App/Sources/DesignSystem/VesselView.swift`. Used by Today hero (`TodayView.swift:128`), tilt-to-pour (`LoggingExtras.swift:33`), Welcome preview (`Onboarding.swift:121`). | Retired per D-21 after the replacing screens pass. |
| Old reef renderer | `ReefScene` + `ReefArt` + `SpeciesPortrait` (`App/Sources/Reef/`). Used by Reef, Year in the reef, Plus welcome, Duo. | Replaced by the scene engine in U3. |
| Semantic colours `textPrimary`, `action`, `accentWater` | Exist in `SipColor` (`Tokens.swift`). | 5.1 values map onto them (table in section 2). |
| `SipMotion` tokens | Exist: `tap` (300/30), `rise` (0.6 s). No collapse spring. | Add `collapse` (220/26). |
| Fifteen species | 15 in `ReefEngine.swift` with camelCase ids (`blueTang`, …). Art uses kebab-case (`blue-tang`). | Registry maps `blueTang`→`blue-tang`, `clownFish`→`clown-fish`, `goldenKoi`→`golden-koi`, `moonJelly`→`moon-jelly`, `seaTurtle`→`sea-turtle` (ghost only). Eleven on the fallback. |
| Search tab | Exists: `Tab(value: .search, role: .search) { SearchView() }` (`RootView.swift:76`). | Removed in TU1.07; `.searchable` on Insights. |
| Deployment floor (D-01) | iOS 26.0, watchOS 26.0 (`project.yml`). | `glassEffect`, `UIGestureRecognizerRepresentable`, `onScrollGeometryChange` are all available at the floor; no guards needed. |
| Screen identifiers `screen.<n>` | Present on the built screens. | Kept (U-03). |

## 2. Token mapping (applied in TU1.01)

| Prompt token | Existing name | Change |
|---|---|---|
| `ink` #0B1220 | `SipColor.ink`, `textPrimary` light | same value |
| `sipBlue` #0B57D0 | `action`, `link` light | same value |
| `water` #2496F0 | `accentWater` (#3B9BFF) | value changes |
| `surfaceAqua`, `deep`, `abyss` | `waterTop`, `waterBottom` | replaced by the lighting gradients |
| `mint` #1AA873 | `success` | same |
| `danger` #E0334E | `danger` (#FF5A6E) | value changes; contrast test must still pass |
| `sun` #FFB22E | `warmth` (#FFA940) | value changes |
| `coral`, `sand`, `selectedTint`, `cardSoft`, `plainBackground` | none | new names in `SipColor` (one system, no second palette) |
| Radii 22/24/28/29/19/21/15 | `SipRadius.card` 20, `bigCard` 30, `button` 26 | replaced by named radii |
| Type styles 5.2 | `SipFont` (9 styles), `BigNumber` 72 pt | `SipFont` extended; `HeroNumber` replaces `BigNumber` on Today |

## 3. Files that change per milestone

| Milestone | Files |
|---|---|
| U1 | `DesignSystem/Tokens.swift`, `Components.swift`, new `DesignSystem/Glass.swift`; `SipCore/SceneLayout.swift`, `LightingClock.swift`; new `Reef/Scene/` (`SceneView`, `ReefWorld`, `ArtStore`, `SpeciesArt`); `Features/RootView.swift` (tabs), `InsightsView.swift`, `SearchView.swift`; `scripts/verify.sh`, `evidence.py`, `contrast_probe.py`; Gallery tests |
| U2 | `Features/TodayView.swift`, `Logging.swift`, `Reef/GoalReachedView.swift`, `RootView.swift` (`ToastHost`); delete `VesselView` use on Today |
| U3 | `Reef/ReefView.swift`, `ReefArt.swift` (delete at the end), `Settings.swift` (themes) |
| U4 | `Onboarding.swift`, `OnboardingPermissions.swift`, `Settings.swift` (paywall, Plus welcome), `Social.swift`, `InsightsExtras.swift`, `LoggingExtras.swift`, `Moments.swift` |
| U5 | `InsightsView.swift`, `DayAndMonth.swift`, `YouView.swift`, `Settings.swift` |
| U6 | `Widgets/*`, `Watch/*`, `WatchWidgets/*`, `Shared/SipActivity.swift` |

## 4. Fix prompt status (TU0.04)

`docs/SIP_FIX_PROMPT_01.md` is not in the repo, so this is inferred from the upgrade prompt only.

| Item | What the upgrade prompt says it is | State in the code |
|---|---|---|
| F-01, F-02 | Tab bar and search (4.5) | Open: a search tab is still present. Rebuilt in TU1.07. |
| F-03 | Toast legibility over anything | Unknown; `ToastHost` exists (`RootView.swift:95`). Rebuilt in TU1.02. |
| F-04 | Placeholder dots in the thirst forecast factor list | Unknown without the fix prompt. Scheduled for U5. |
| F-05, F-06 | Not described | Unknown. Owner to supply the fix prompt or close them. |

## 5. Pack check (TU0.03)

`python3 -I scripts/check_pack.py`: 69 screens, 13 surfaces, 7 not redesigned; 5 species and 11 scenery assets; 139 files referenced, **0 missing**. Figma MCP: the Figma server needs authentication in this session (not connected); the pack was used alone, as 0.2 allows.

## 6. Spike results

Art route A (all 16 assets match), scene budget passes only with cached art and shafts, pour needs the UIKit long-press recogniser, `glass.dark` needs tint 0.80. Numbers and files: Gate A report in `docs/STATUS.md`, raw data in `docs/evidence/sip2/spikes/`.

## 7. Risks

1. No git: no rollback point before a presentation-layer rewrite. Highest risk; owner decision.
2. Assumed services (sound, haptics toggle, Gallery, verify script) do not exist; building them is scope the prompt treats as already done.
3. SwiftUI gestures on scroll content block scrolling (SP-U3); pour must use the UIKit recognizer.
4. The simulator proxy says nothing about device frame pacing, memory or thermal behaviour (U-10).
5. Debug spike code (`App/Sources/Spikes/U0Spikes.swift`, `UITests/PourScrollSpikeTests.swift`, the `-SipSpike` hook in `SipApp.swift`) must be deleted in U1.
6. The free personal signing team (see HANDOFF) caps device testing at 7-day profiles; Gate B needs the owner's phone.
