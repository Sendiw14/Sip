# SIP UPGRADE PROMPT 02: rebuild the look and feel as Sip 2.0

Kickoff line for the agent:

```
Read docs/SIP_UPGRADE_PROMPT_02.md completely. Execute U0 and stop at Gate A.
```

## 0. Read this first

### 0.1 What this file is

The app is built and works. Its design is not good enough: the reef reads as clip art, the Today vessel is a blue rectangle, and Today and Reef feel like two different apps. This file replaces the presentation layer with the Sip 2.0 direction and adds the motion, haptics and sound that make it feel alive. It does not change what the app does.

`docs/MASTER_PROMPT.md` stays in force for behaviour, engines, data, privacy, safety, testing rules, git rules and reporting. Where this file and the master prompt disagree about how something looks, moves or feels, this file wins. Where they disagree about anything else, the master prompt wins and you report the conflict at the next Gate.

### 0.2 Owner quickstart (the human does this once)

1. Save this file as `docs/SIP_UPGRADE_PROMPT_02.md`.
2. Unzip `sip2-design-pack.zip` so the repo has `design/sip2/` (it holds `README.md`, `screens.json`, `tokens.json`, `screens/`, `surfaces/`, `layers/`, `art/`, `overview/`).
3. Optional but better: keep the Figma MCP server connected. The file is `https://www.figma.com/design/wqOppa7WLt2o0VVqxAjP35` (file key `wqOppa7WLt2o0VVqxAjP35`). The pack is enough to work without it.
4. Start the agent in the repo root with the kickoff line.

### 0.3 Evidence tags used in this file

| Tag | Meaning |
|---|---|
| `[Figma2]` | Read from the Sip 2.0 Figma file on 2026-12-21. The pack holds the same values. |
| `[derived]` | A rule written for this prompt because the design does not draw the case. The owner approves each one at a Gate. |
| `[sample]` | A starting value to tune. Lives in one config file and is listed in every Gate report. |
| `[verify]` | An API or tool name from memory. Check it against the SDK you build with before using it. |
| `[assumed]` | A fact about the repo taken from the master prompt, not from the code. U0 checks it. |

### 0.4 What the author of this file could and could not check

Checked: every screen id, node id and image path in section 8 comes from `design/sip2/screens.json`, which was generated from the Figma file. The 86 screens of the first design are all accounted for (69 redesigned screens, 13 surface mocks, 7 without a new design). The layered species files render pixel-identical to their sources.

Not checked: this file was written without access to the repository. Type names, file paths and script flags quoted from the master prompt are `[assumed]`. No Swift in this file has been compiled. The motion, haptics and sound have never been prototyped, so nobody knows yet how they feel. That is why Gate B exists.

### 0.5 Contents

1 Mission and rules · 2 Operating protocol · 3 Design sources · 4 Decisions · 5 Design system 2.0 · 6 The scene engine · 7 Interaction, motion, haptics, sound · 8 Screen manifest · 9 Accessibility, dark, text size · 10 Performance · 11 Testing and evidence · 12 Milestones and Gates · 13 Models and effort · 14 Reporting and done · 15 Owner-only steps · Appendix A pack contents · Appendix B art format

---

## 1. Mission and rules

### 1.1 Mission

Make the app be the water. Today is the surface of the user's reef and the Reef tab is the dive below it: same water, same fish, same light. Progress is the water level on the whole screen, with no card and no ring. Logging is something you do to the water: tap it, or hold it and pour.

The bar is the quality of the recent Apple Design Award winners for visuals and for delight. That is a target to work toward, not a prediction. What gets the app there is not more effects. It is one idea carried through every screen, running smoothly on a real phone.

### 1.2 Rules (these add to the master prompt's N-01 to N-16; none is removed)

| ID | Rule |
|---|---|
| U-01 | Behaviour does not change. Engines, data model, sync, notifications, purchases, privacy and safety logic keep their tests and keep passing. If a visual change needs a behaviour change, stop and list it for the next Gate. Section 4 lists the only approved behaviour changes. |
| U-02 | Inspect before editing. U0 maps the real code first. Where this file names a type, path or flag that does not exist, use the real one and record the mapping in `docs/UPGRADE_AUDIT.md`. |
| U-03 | Restyle in place. Keep each screen's state, view model, navigation, deep links and `screen.<n>` identifier. Replace the view body. Do not fork a second copy of a screen. |
| U-04 | One scene engine. Every screen that shows water or reef uses the engine in section 6. No screen draws its own water. |
| U-05 | Art comes from `design/sip2/art/`. Do not redraw, restyle or "improve" the species and scenery, and do not invent new species art (4.8 covers species without art). |
| U-06 | Every motion has a Reduce Motion behaviour and a Low Power behaviour, written in section 7 before it is built. |
| U-07 | Nothing is only reachable by a gesture. Hold to pour, drag, tilt and scrub each have a button or accessibility action that does the same job. |
| U-08 | Text on the scene must be readable. Measured contrast decides, not the mock (9.1). |
| U-09 | Budgets are measured (section 10). An effect that misses its budget is simplified, not shipped hitching, and the cut is reported. |
| U-10 | Do not claim how it feels. Haptics, sound, tilt and real frame pacing are Unverified until the owner tests on a phone. Say so in every report. |
| U-11 | Git: the owner is the only author and committer. No co-author trailers, no AI attribution anywhere, no push. The hooks from the master prompt stay installed. |
| U-12 | No emoji anywhere. System fonts only. No third-party code, fonts, sounds or art. |
| U-13 | Between Gates, do not ask questions. Make the safest reversible choice, log it in `docs/DECISIONS.md`, continue. At a Gate, stop. |
| U-14 | No new minimum OS. Everything builds at the deployment floor of D-01. Any newer API is isolated and guarded as the master prompt's 3.3 requires. |

### 1.3 Out of scope

New features, new species art, iPad layouts, a server, analytics, changes to health constants, changes to prices, the debug-only Smart bottle screen beyond new tokens.

---

## 2. Operating protocol

### 2.1 Files you maintain

| File | Purpose |
|---|---|
| `docs/UPGRADE_AUDIT.md` | Written in U0: the real structure, the mapping from names in this file to names in the code, what will change, risks. |
| `docs/STATUS.md` | Add a section "Upgrade 02" with milestone and task status, the same way as before. |
| `docs/DECISIONS.md` | Add D-16 (changed) and D-17 to D-27 from section 4, and every `[derived]` rule you apply. |
| `docs/evidence/sip2/` | Screenshots, audits, fidelity notes, motion stills, performance numbers for this upgrade. |
| `docs/OWNER_TODO.md` | Device checks and decisions the owner owes (section 15). |
| `docs/ASSETS.md` | Provenance of the new art: drawn for Sip in the Sip 2.0 Figma file, exported to `design/sip2/art/`. |

### 2.2 Order of work per screen

1. Read its row in section 8 and its entry in `design/sip2/screens.json`.
2. View its image in `design/sip2/screens/`. If the Figma MCP server is connected, also call `get_design_context` for its node with `clientLanguages: "swift"` and `clientFrameworks: "swiftui"` `[verify]`. Treat the returned code as a description of structure, never as code to paste.
3. If a file for it exists in `design/sip2/layers/`, read it for exact boxes, fills and type styles.
4. Find the existing view by its `screen.<n>` identifier. Keep state and navigation. Rebuild the body from tokens and components (section 5) and the scene engine (section 6).
5. Add or update its Gallery entry and fixture, render the variants (11.2), run the accessibility audit, write the fidelity note (11.3).
6. Run the narrowest tests, then `scripts/verify.sh quick` `[assumed]`, commit, update `STATUS.md`.

### 2.3 Gates

Gates stop the run after U0 (Gate A), U2 (Gate B), U5 (Gate C) and U7 (Gate D). Use the Gate report format of the master prompt (2.3) and add three lists: `[derived]` rules applied and awaiting approval, effects cut or simplified for budget, and items that need a real phone.

### 2.4 Git

Same rules as the master prompt (2.8). Branch per milestone, `milestone/U<n>-<name>`, merged into `main` with `--no-ff` only after `scripts/verify.sh full` passes. Task ids go in commit subjects, for example `TU2.04 add hold to pour`.

### 2.5 If something fails twice

Follow the master prompt's failure protocol (2.9). In addition: when an effect cannot hit its budget after two attempts, apply its Low Power behaviour as the default, record the cut, and move on. A calm screen that never hitches beats a rich one that does.

---

## 3. Design sources

### 3.1 Precedence for anything visual

1. An explicit rule in this file.
2. The Sip 2.0 Figma file and the pack (`design/sip2/`). They hold the same designs. If they differ, Figma is newer; say so in the fidelity note.
3. The first Figma file (`ES6PmQ4S7pGR1jRTOvNjyx`) and `design/figma-inventory.json`, only for copy, states and screens the new file does not draw.
4. The master prompt's design sections 9 and 10, only where nothing above speaks.

### 3.2 What the pack holds

| Path under `design/sip2/` | What it is |
|---|---|
| `README.md` | How to use the pack |
| `screens.json` | The 69 screens: id, Figma node, name, section, tier, the old screen numbers each replaces, image path, and a behaviour note per screen. Also the 13 surface mocks and the 7 old screens without a new design |
| `tokens.json` | Colours, gradients per lighting, glass recipes, type styles, radii, sizes, and the Today layout numbers with test vectors |
| `screens/` | 69 PNG renders, one per screen, 402 by 874 |
| `surfaces/` | 14 PNGs: the widgets and Watch board and one crop per surface |
| `layers/` | 18 layer trees of the key screens with exact boxes, fills and type styles |
| `art/` | `manifest.json`, 5 species and 11 scenery SVGs, 25 per-layer species SVGs, 16 reference renders, a contact sheet |
| `overview/` | 9 JPGs, one per section, for a quick look |

All renders are 1x at 402 by 874 points. For exact numbers use `tokens.json` and `layers/`, not a ruler on the image.

### 3.3 Things the design draws that you must not copy literally

| ID | In the design | What to build |
|---|---|---|
| DD-01 | Status bar, Dynamic Island and home indicator | Mock chrome. The system draws these. |
| DD-02 | A white pill tab bar with a tinted selected tab | The native `TabView` with four tabs and the system glass (4.5). Do not draw a custom bar. |
| DD-03 | Glass as a tinted fill with a background blur | The system glass material tinted to the token (5.4). |
| DD-04 | Sheets drawn on a dimmed Today | System sheets with detents. The system dims. |
| DD-05 | Fixed fish, positions and counts | The user's real reef from the shared world (6.5). Mocks are illustrations. |
| DD-06 | Sam, Maya, 13 December 2026, 1,450 ml, 12-day streak | Fixture data. Views render from state (master N-03). |
| DD-07 | Paywall prices "$29.99", "$3.99" and "Free trial first" | Sample text. Prices and offers come from StoreKit (4.10). |
| DD-08 | The too-much-water sheet over a Today that reads 1,450 ml | The sheet appears over the real state, which is above the limit. |
| DD-09 | Search drawn as a pushed screen; its caption says it finds drinks, days and settings | Search is pull-down in Insights and keeps its built scope: drinks and notes (4.4). |
| DD-10 | The found Sea Turtle | Only its silhouette exists. See 4.8. |
| DD-11 | Plankton dots close to the paywall text | Particles never spawn inside a text block's box plus 8 pt (6.7). |
| DD-12 | Small white text placed straight on the water or reef | Give it a glass capsule or a scrim when measured contrast is under the limit (9.1). |
| DD-13 | "Reefdex 4 of 15", "6 fish", "Level 4" | Counts come from the reef engine. |
| DD-14 | The hot-day line "Weather · Data sources" | The existing Apple Weather attribution component with the legal link (master G-08). |

### 3.4 Things the design does not draw

Each is in scope. Build the `[derived]` rule given, show it in the Gallery, and list it for approval.

| ID | Not drawn | Rule |
|---|---|---|
| ND-01 | Today between about 82 percent and the goal | 6.3 pinning rule `[derived]` |
| ND-02 | Dawn and dusk | 6.4 interpolation `[derived]` |
| ND-03 | Dark appearance of the plain screens | 9.3 `[derived]` |
| ND-04 | Large text sizes and small phones | 9.4 `[derived]` |
| ND-05 | Eleven of the fifteen species, and the found Sea Turtle | 4.8 |
| ND-06 | Reef themes other than the day lagoon and the night reef | 6.4 theme rule `[derived]` |
| ND-07 | Loading, error and permission-denied states of the redesigned screens | Keep the built states; restyle with the 2.0 components (5.5) |
| ND-08 | Old screens 41 and 77, and old dark screens 63, 64, 66, 67, 68 | Section 8.4 |
| ND-09 | Landscape, iPad | Unchanged from the master prompt (G-14) |

---

## 4. Decisions

Add these to `docs/DECISIONS.md`. D-16 follows the owner's instruction to drop the search tab. D-17 to D-21 follow the Sip 2.0 design the owner asked for. D-22 to D-27 are defaults. The owner confirms or changes all of them at Gate A.

### 4.1 D-17 One world

Today and Reef render the same reef state through one shared model (6.5). A fish that swims near the surface on Today is the same fish, in the same place, when the user opens Reef.

### 4.2 D-18 Light follows the clock, not the appearance setting

Scene screens are lit by local time: dawn, day, dusk, night, plus a hot-day variant. The plain screens follow the system light and dark appearance. The Appearance control in Settings (Auto, Light, Dark) sets the app's colour scheme as before, and also the scene: Light holds the scene at day, Dark holds it at night, Auto follows the clock.

Clock bands when no sun times are known `[sample]`: dawn 05:30 to 07:30, day 07:30 to 17:30, dusk 17:30 to 19:30, night otherwise. When the weather provider already supplies today's sunrise and sunset `[verify]`, use those with a one hour blend around each. Do not request location for this.

### 4.3 D-19 Hold to pour is the main gesture

Section 7.2. The quick-add buttons and the log sheet stay. This is an approved behaviour addition: it is a new way to call the existing log use case, not a new kind of log.

### 4.4 D-16 (changed) Search

The search tab is removed. Search is `.searchable` on the Insights root, revealed by pulling down, with the scope it already has (drinks and notes). Deep links and App Intents that opened the search tab open Insights with search active. This supersedes the references to a search tab and a search button in `docs/SIP_FIX_PROMPT_01.md` (F-02).

### 4.5 D-20 Tab bar

Native `TabView`, four tabs in this order: Today (`drop.fill`), Insights (`chart.bar.fill`), Reef (`fish.fill`), You (`person.fill`) `[verify]` each symbol name exists. Tint `sipBlue`. The bar minimises on scroll on Today and Reef (`tabBarMinimizeBehavior(.onScrollDown)` `[verify]`). Every pushed screen hides it (`.toolbar(.hidden, for: .tabBar)` `[verify]`) and shows it again on pop without a layout jump. Content never shows through the bar: scroll content has a bottom margin for it and the soft bottom edge effect is on (`scrollEdgeEffectStyle(.soft, for: .bottom)` `[verify]`). This absorbs F-01 and F-02 of the fix prompt.

### 4.6 D-21 The old vessel is retired

The blue vessel card (`VesselView` `[assumed]`) and the old reef renderer are deleted once the screens that used them pass their evidence in the new form. Git keeps the history. Widgets, the Watch and other surfaces get the simplified water fill of 8.3, not the full scene.

### 4.7 D-22 Art pipeline

The SVG files in `design/sip2/art/` are the source of truth. Spike SP-U2 picks one of two routes and the same route is used for all art:

- Route A (try first): per-layer SVGs in the asset catalog with vector data preserved, drawn as resolved images in `Canvas`.
- Route B: a script `scripts/gen_art.py` that reads the SVGs and writes Swift path code into the reef package. Appendix B lists the exact SVG features to support.

No SVG is parsed at run time. Either way a test renders every asset and compares it with `design/sip2/art/reference/<name>@3x.png` (11.1).

### 4.8 D-23 Species without 2.0 art

Four species have 2.0 art: Blue Tang, Clown Fish, Golden Koi, Moon Jelly. The Sea Turtle has a silhouette only. The reef engine has fifteen species `[assumed]`.

- A species with 2.0 art uses it everywhere.
- A species without it keeps its current renderer, restyled with the paper-cut rules of 6.6 (flat fills, one top highlight, a darker fin layer, no outlines), so the reef still works for every user.
- A registry maps species id to art. Adding a new SVG set later needs a manifest entry and a regenerate, not a code change. A test fails if a species has neither art nor a fallback.
- Every Gate report lists the species still on the fallback as "art pending". Do not draw new species yourself.

### 4.9 D-24 Dark appearance of plain screens

Keep the dark values of the existing semantic colours unless a contrast test fails. Apply the new shapes, spacing and type. Details in 9.3.

### 4.10 D-25 Paywall wording comes from StoreKit

Plan cards show `displayPrice` `[verify]`. The line under the yearly price and the main button depend on the product's introductory offer:

| Offer on the selected product | Line under the price | Button |
|---|---|---|
| Free trial | "{length} free first" | "Try free, then {price} a year" |
| No introductory offer | nothing | "Subscribe for {price} a year" |
| Price not loaded | skeleton | disabled, with the existing retry state |

The renewal and cancellation line, Restore purchases, Terms and Privacy stay as built. Never show a trial the product does not have.

### 4.11 D-26 Sound

The droplet sound stays. Add one pour sound that rises in pitch with the amount (7.5). Both obey the existing Sound toggle and the ring/silent state. If the pour sound cannot be made to sound good from synthesis, leave it out and say so. It is the first thing to cut.

### 4.12 D-27 Tap ripple

The tap ripple of old screen 58 stays for taps on the quick-add buttons (7.1 M-02). Old screen 58 is now the hold-to-pour state.

---
## 5. Design system 2.0

Everything here goes into the existing design-system package (`SipDesignSystem` `[assumed]`). Views use tokens only. The lint rule that rejects raw colours outside the token files stays on.

### 5.1 Colour `[Figma2]`

Full list in `design/sip2/tokens.json`. Core palette:

| Token | Value | Use |
|---|---|---|
| `ink` | #0B1220 | Text and icons on light |
| `sipBlue` | #0B57D0 | Actions, selected state, accents on light |
| `surfaceAqua` | #58CBF8 | Top of the water |
| `water` | #2496F0 | Water mid tone, charts |
| `deep` | #1259C3 | Deeper water |
| `abyss` | #0A2F7A | Deepest water, dark glass tint |
| `sand` | #F6E7C3 | Seabed |
| `coral` | #F0496A | Goal dots, reef accent |
| `sun` | #FFB22E | Streak flame, warmth |
| `mint` | #1AA873 | On pace, success, toggles |
| `danger` | #E0334E | Destructive actions only |
| `selectedTint` | #DDE7F8 | Selected chip and preset on light |
| `cardSoft` | #F1F6FC | Soft cards on white pages |
| `plainBackground` | #F4F7FB | Plain page base |

Text on light: primary `ink`, secondary `ink` at 62 percent, tertiary at 55 percent, disabled at 30 percent. Text on water: white, secondary white at 85 percent. Icon tiles use the icon's accent at 14 percent behind the accent at full strength (accents: `sipBlue`, violet #7B4FE0, `coral`, `sun`, teal #17A596, brown #8A5A2B, `mint`).

Map these onto the existing semantic colour names (`textPrimary`, `action`, `accentWater` and so on `[assumed]`) and change values there. Do not add a second colour system beside the first.

### 5.2 Type `[Figma2]`

SF Pro Rounded for numbers, titles, controls and body. SF Pro for the tab labels and legal lines. Every style maps to a Dynamic Type text style so it scales; the sizes below are the default size.

| Role | Style | Where |
|---|---|---|
| Hero number | Rounded Heavy 104, line height 104, tracking -2 percent | Today |
| Flood number | Rounded Heavy 92 | Goal reached |
| Dial number | Rounded Heavy 68 | Log sheet |
| Stat hero | Rounded Heavy 60 | Insights average |
| Large title | Rounded Bold 34 | Tab roots |
| Page title | Rounded Bold 30 | Pushed screens |
| Section title | Rounded Bold 28 | Onboarding headlines, greeting, hero unit |
| Stat value | Rounded Bold 24 | Stat cards |
| Sheet title | Rounded Bold 20 | Sheets |
| Quick add | Rounded Bold 19 | Quick-add amount |
| Button, percent | Rounded Bold 17 | Primary buttons, hero percent |
| Row title | Rounded Semibold 16 and 15 | List rows, cards |
| Chip | Rounded Semibold 14 and 13 | Chips, tags |
| Body | Rounded Medium 15 | Descriptions, hero label |
| Footnote | Rounded Medium 13 | Group labels, helper text |
| Caption | Rounded Medium 12 and 11 | Sub-labels, scale ticks |

### 5.3 Shape and spacing `[Figma2]`

Page margin 20. Floating chrome margin 16. Gap between cards 16; between a group label and its card 8. List row height 54 with 14 horizontal and 10 vertical padding and a 36 pt icon tile (radius 12). Corner radius: list card 22, soft card 24, glass card 24, primary button 28 (height 56), quick add 29 (118 by 58), chip 19 (height 36), preset 21 (height 42), pace chip and tags 15, back button a 44 pt circle. Sheets use the system sheet corner.

### 5.4 Glass

Three recipes. In the app each is the system glass material (`glassEffect` in a `GlassEffectContainer` where shapes sit close together `[verify]`), tinted to match:

| Recipe | Figma stand-in | Use |
|---|---|---|
| `glass.light` | white at 74 percent, 1 pt white stroke at 90 percent, shadow #061A45 at 22 percent y 8 blur 24 | Cards and chips over the day scene |
| `glass.lightSolid` | white at 96 percent, same stroke and shadow | Quick-add buttons, the undo toast |
| `glass.dark` | `abyss` at 42 percent, 1 pt white stroke at 28 percent, same shadow | Chips and buttons under water and at night, the Other button |

Reduce Transparency and Increase Contrast swap glass for a solid fill with a 1 pt divider (master G-13). SP-U4 checks that text on tinted system glass passes contrast over the brightest and darkest parts of the scene; if it does not, raise the tint until it does and record the value.

### 5.5 Components

Update the existing components in place and add the new ones. Each has a Gallery page with all states, light and dark where it applies, the largest text size, and Reduce Transparency.

| Component | Spec | Notes |
|---|---|---|
| `HeroNumber` (new) | Number in the hero style with the unit beside it, a contact shadow on the water, colour by 6.3 | Uses the existing number roll transition |
| `HeroLabel` (new) | Percent in `sipBlue` Bold 17 plus "{n} ml to go" in body | At zero: "Fresh day" plus the goal |
| `PaceChip` | White at 85 percent capsule, 8 pt dot, Semibold 13 | Dot `mint` on pace, `sun` for hot day and quiet states, text from the pace engine |
| `GoalLine` (new) | 1.5 pt dashed line at the goal height with a right-aligned label "Goal · {goal}" | Colour by lighting |
| `QuickAddButton` | 118 by 58, amount over label | `glass.lightSolid`; the Other button is `glass.dark` |
| `GlassCard` | Radius 24, icon tile, title, subtitle, chevron | The next-sip card, light-day card, first-glass card |
| `GlassChip`, `SceneTag` | Capsule on `glass.light` or `glass.dark` | Reef chip, species tag, arrival tag, offline line |
| `ToastHost` | `glass.lightSolid` capsule, icon tile, two lines, Undo | Sits 12 pt above the next-sip card, never over the tab bar; text passes 4.5:1 over anything (absorbs F-03) |
| `SipButton` | Primary: `sipBlue` fill, white Bold 17, height 56, radius 28. Secondary: `cardSoft` fill, `sipBlue` text. On scene: white fill, `sipBlue` text. Destructive: `danger` fill | |
| `SipChip` | Selected `sipBlue` with white text; default `ink` at 6 percent | Kinds, activity, climate, energy |
| `Preset` | Selected `selectedTint` with `sipBlue` text | Log sheet amounts |
| `Segmented` | Track `ink` at 6 percent, white selected pill, Semibold 14 | Week or month, appearance, reminder style |
| `ListCard`, `ListRow` | White card radius 22, 54 pt rows, icon tile, title, value, chevron or control | All plain screens |
| `StatCard` | `cardSoft`, radius 22 to 24, label over value | Insights, You |
| `VolumeDial` | Tick ruler with a `sipBlue` needle, 10 ml detents | Log sheet |
| `LiveGlass` (new) | Small glass that fills with the dial | Log sheet preview |
| `WaterColumn` (new) | Rounded column, track `ink` at 5 percent, fill with the water gradient and a wave top | Insights week, recap |
| `MiniWater` (new) | A small still water fill with a wave top and one or two still fish | Duo glasses, widgets, Watch, share card |
| `SheetScaffold` | Grabber, title, content, primary and secondary action | All sheets |
| Empty, loading, error, offline states | Restyle the built ones with these components | Never a blank screen |

---

## 6. The scene engine

One engine draws every water and reef view. It lives in the reef package (`SipReef` `[assumed]`), with the pure layout maths in the design-system package so it can be unit tested without a view.

### 6.1 Parts

| Part | Job |
|---|---|
| `SceneLayout` | Pure geometry: waterline height for a progress value, where the hero number sits, safe boxes for text. No SwiftUI state. |
| `SceneLighting` | A value type holding every colour, gradient stop and opacity of the scene for one moment. Interpolates between two lightings. |
| `LightingClock` | Turns local time, the Appearance setting and the hot-day flag into a `SceneLighting`. Injectable clock. |
| `ReefWorld` | Observable model shared by Today and Reef: the entities from the reef engine's state, their positions, the simulation step. Seeded and deterministic. |
| `SceneCamera` | Where the view looks: `surface` for Today, `garden` for Reef, and a value in between for the dive. |
| `SceneView` | The SwiftUI view that draws the layers. Takes a camera, a progress value, a lighting and the world. |
| `ArtStore` | Resolves and caches the art once per size class. |

### 6.2 Layers, back to front `[Figma2]`

Exact boxes and fills for the 402 by 874 frame are in `design/sip2/layers/S0202-today.txt` and `S0501-reef.txt`.

| Layer | Today (camera at the surface) | Reef (camera in the garden) |
|---|---|---|
| Sky | Vertical gradient by lighting, plus a sun or moon glow | Not visible |
| Cloud, stars | One soft cloud by day; stars and a moon at night | Not visible |
| Goal line and scale | Dashed goal line, ticks at the right edge, a "1 L" mark | Not visible |
| Water body | From the waterline down: back wave, body gradient, white crest, surface sheen | The whole screen, with a surface light at the top |
| Light shafts | Five soft shafts from the surface, blurred | Same, longer, stronger |
| Far reef | One dark ridge | Two ridges |
| Rocks, kelp, coral | Low band at the bottom, partly behind the chrome | The garden on the sand |
| Sand and caustics | Not visible | Sand from about three quarters down, with caustic lines |
| Fish and jelly | The user's fish in the top band of water | All of them |
| Bubbles, plankton | A few | More |
| Depth shade | Darkens the bottom 220 pt | Not used |
| Night shade and glow | At night: a dark wash over the water, plankton that glows, a glow behind the jelly | Same |
| Chrome | SwiftUI on top | SwiftUI on top |

Static layers (sky, far reef, rocks, sand, coral that is not growing) are drawn once into a cached image per size and lighting step, and redrawn only when one of those changes. Only water, shafts, kelp sway, creatures and particles are drawn per frame.

### 6.3 Waterline and the hero number `[Figma2]` and `[derived]`

On the reference frame the goal line is at y 170 and the empty line at y 700. The waterline for progress p (0 to 1) is:

```
y(p) = min(660, 700 - 530 * p)
```

So a new day still shows a shallow pool, and the water meets the goal line exactly at the goal. The hero number's top is 102 pt above the waterline, the hero label 129 pt above, the pace chip 134 pt above, and the contact shadow sits 2 pt below the waterline.

For other screen sizes `[derived]`: the goal line sits 46 pt below the bottom of the date line, and the empty line sits 90 pt above the top of the tab bar. `y(p)` runs between them in the same proportion, and the 40 pt minimum pool stays 40 pt.

Check values for the reference frame (use them as test vectors; they are also in `tokens.json`):

| Progress | Waterline y | Drawn in |
|---|---|---|
| 0 | 660 | S0201 |
| 0.50 | 435 | S0208 |
| 0.58 | 393 | S0202 |
| 0.652 | 354 | S0203 |
| 0.68 | 340 | S0204 |
| 1.00 | 170 | not drawn (flood follows) |

Near the top `[derived]` (ND-01): the number would run into the title. When the hero label would rise above 12 pt under the date line, the label, chip and number stop there and the water keeps rising over them. As the waterline passes the middle of the number, the number, unit and label switch from `ink` to white and the contact shadow fades out. Above the goal the app shows the flood (7.3) once, then Today rests with the waterline at the goal line and the pinned number in white.

When the day's goal changes (hot day, edited goal) the goal line stays at its place and the water moves, because the level is a share of the goal.

### 6.4 Lighting `[Figma2]` and `[derived]`

Drawn states and their values (all in `tokens.json`):

| State | Sky | Extras |
|---|---|---|
| Day | #BDE3FF to #FFF3E2 by 45 percent | Warm sun glow top right, one cloud, shafts at full strength |
| Hot day | #FFDDB0 to #FFF0DA by 50 percent | Larger orange glow, heat shimmer over the surface (7.1 M-12) |
| Night | #050A24, #0E1A52 at 28 percent, #22327A from 45 percent | Stars, a moon with a glow, cloud at 12 percent, shafts at 35 percent, a #040A2B wash at 40 percent over the water, glowing plankton. Header text, hero number and goal line turn white and the header chip turns to dark glass, as S0207 draws |
| Reef day | #1F8FE8, #1669D2, #0E47AC, #082668 | Surface light top left |
| Reef night | #0C1C66, #081247, #050A2E, #03061C | A #030824 wash at 50 percent, moonbeams at half strength, glow |

Dawn and dusk `[derived]` (ND-02): blend night to day through a warm horizon. At the midpoint the sky runs #5A6BB8 at the top to #FFD9B8 at the horizon, the glow is #FFB98A, stars are at 30 percent. `[sample]` values; show both in the Gallery for approval.

Lighting changes are a slow cross-fade (2 s) when the band changes while the app is open, and immediate at launch.

Reef themes `[derived]` (ND-06): a theme is a `SceneLighting` variant plus a flora set. Coral reef is the day set above. Night reef is the reef-night set at any hour. Kelp forest and Lagoon are not drawn: derive them by shifting hue and shaft strength only (Kelp forest greener and darker with more kelp; Lagoon lighter with a higher sand line), keep the same art, and show both in the Gallery for approval.

### 6.5 The shared world

`ReefWorld` is built from the reef engine's persisted state and its stored seed, as the old renderer was. It owns position, heading, speed and depth band for each creature and steps a simple flocking simulation (separation, alignment, cohesion, wander, bounds, depth bands), as the master prompt describes (10.6). It is one instance for the app session, injected through the environment. Today and Reef both read it, so positions carry across the tab switch. Widgets and other extensions do not run it.

Today's camera shows the water between the waterline and the bottom; the world's depth is mapped so the upper band of the reef is what Today sees. With little water (below about 20 percent `[derived]`) fish stay out of view and only the seabed band shows, as S0201 draws.

The world pauses when no scene is visible: the app is in the background, the visible tab is Insights or You, or a full-height cover hides the scene. It runs at 30 frames a second in Low Power Mode or when the thermal state is serious, and it does not animate at all under Reduce Motion (creatures hold a still pose).

A fixed-time mode (`-SipSceneTime <seconds>` and `-SipLighting <state>` launch arguments) freezes time and lighting so Gallery screenshots are repeatable.

### 6.6 Creatures and plants

Each species file has named layers (Appendix B). Animate the layers, not the whole picture:

| Kind | Motion `[sample]` |
|---|---|
| Fish | Tail rotates about its pivot by up to 14 degrees each way at 2 to 3.5 beats a second, faster with speed. Body counter-rotates up to 2 degrees. Side fin flaps up to 16 degrees at half the tail rate. The fish faces its heading (flip horizontally to swim left) and tilts up to 10 degrees with climb. |
| Jelly | The bell squashes to 92 percent height and back every 2.4 s. Tentacles trail with a 0.2 s lag and sway up to 6 degrees. It drifts up on each pulse and sinks slowly between. |
| Turtle ghost | Glides on a slow path at 26 percent opacity with a 1.5 pt blur; sharper with each goal day toward arrival (7.1 M-11). |
| Kelp | Sways from the base, up to 5 degrees at the tip, period 5 to 7 s, each plant out of phase. |
| Anemone | Tips sway up to 3 degrees. |
| Coral, rock, sand | Still. A new coral grows in once (7.3). |
| Bubbles | Rise with a slight wobble and fade near the surface. |

Paper-cut rules for anything you must draw in code (water, shafts, fallback species): flat fills, soft top-to-bottom gradients, one light from above, crisp edges, no outlines, no drop shadows inside the scene.

Sizes: on Reef a Blue Tang is about 136 pt long, a Golden Koi 130, a Clown Fish 52 to 68, a Moon Jelly 60 wide. On Today they are about 80 percent of that. Far fish are smaller, at 45 to 55 percent opacity. `manifest.json` holds these.

### 6.7 Particles and text

Plankton, bubbles and stars never spawn or drift inside the box of any text or control plus 8 pt. `SceneView` takes a list of keep-clear boxes from its chrome for this.

---

## 7. Interaction, motion, haptics, sound

Springs and durations use the existing motion tokens (`SipMotion` `[assumed]`): tap and sheet spring stiffness 300 damping 30; collapse spring 220 and 26; water rise 0.6 s spring. Do not add ad hoc curves.

The table in 7.1 replaces the master prompt's signature moments where they overlap. A moment of the master prompt that is not listed here (the dial detents, the bottle scan snap, the Ask Sip receipt chips, the streak flame, the share card preview) stays as built and takes the new tokens.

### 7.1 The moments

| ID | Moment | What happens | Haptic and sound | Reduce Motion | Low Power | Built with `[verify]` |
|---|---|---|---|---|---|---|
| M-01 | Living surface | Two wave layers drift at different speeds; the level springs to each new total; tilting the phone leans the surface up to 4 degrees | None at rest | Still surface; level changes with a 0.15 s fade | 30 fps, no tilt | `TimelineView(.animation)`, `Canvas`, CoreMotion device motion with a low-pass filter |
| M-02 | Tap to log | A ripple spreads from the button, the level rises, the number rolls, a "+250 ml" chip floats up and fades | One soft thud, heavier for bigger drinks; droplet sound | Number and level change in place | No ripple shader | `layerEffect` ripple shader, `contentTransition(.numericText())`, `sensoryFeedback` |
| M-03 | Hold to pour | Section 7.2 | Tick every 50 ml; pour sound rising | Works the same without the stream animation | 30 fps | Long press then drag gesture, `Canvas` stream |
| M-04 | Fish arrive | After a log that earns a fish, it swims in from the nearer edge, circles once, joins the others | Light tap as it settles | It fades in at its place | Same as normal | World entity with a scripted path |
| M-05 | Sky follows the day | 6.4 | None | Same (it is slow) | Same | `MeshGradient` or layered gradients interpolated by `LightingClock` |
| M-06 | Scroll to dive | Scrolling Today moves the camera under the surface: the scene slides up, a veil deepens, the header collapses into one glass bar showing title, total and percent, today's mix and sips scroll in | None | The header swaps without the camera move | Same as normal | `onScrollGeometryChange`, collapse spring |
| M-07 | Goal flood | Section 7.3 | Rising three-beat pattern | Section 7.3 | No particles | Core Haptics pattern, `Canvas` particles |
| M-08 | Dive in | Choosing the Reef tab moves the camera from the surface to the garden in 0.6 s; near layers move further than far ones | Soft tick on arrival | Cross-fade | Cross-fade | Camera value animated on the shared world; layer parallax |
| M-09 | Schooling | Fish wander, keep apart, scatter from a touch and drift back | Light tap on scatter | Still poses | 30 fps | The world's simulation in `Canvas` |
| M-10 | Tap a fish | It pauses, turns toward you and a tag opens with its name and what brought it; the tag can grow into the species screen | Selection tick | Tag appears without the turn | Same | Hit test in the world; glass morph; zoom navigation transition |
| M-11 | New arrival | The ghost sharpens with each goal day and swims in on the day it is earned | Success pattern | It appears | Same | Opacity and blur keyed to progress; scripted path |
| M-12 | Heat shimmer | A slow shimmer along the surface on hot days | None | Hidden | Hidden | `distortionEffect` shader, 3 s loop |
| M-13 | Look around | On Reef, drag to pan a little past each edge with depth parallax; the gyroscope adds a slight shift | None | No parallax | No gyroscope | `DragGesture`, CoreMotion |
| M-14 | Reef swim | After 4 s without a touch `[sample]` the chrome and tab bar fade out; any tap brings them back; fish follow a held finger | None | Chrome stays | Same | Idle timer, opacity |
| M-15 | Splash | A drop falls, hits the surface, rings spread, the wordmark settles, the water rises into Welcome with no cut; tap skips; about 1.6 s | One soft tap on impact | Wordmark fades in | Same | `Canvas` and `keyframeAnimator`; first frame equals the static launch screen |
| M-16 | Numbers and charts | Numbers roll; water columns fill with a wave; chart lines draw left to right; scrubbing ticks | Selection tick per day or drink while scrubbing | Instant | Same | Swift Charts, `numericText` |
| M-17 | Duo splash | A ripple crosses from one glass to the other; on receive, a ripple crosses your water before the sheet rises | Double tap on receive | No ripple | No ripple | Ripple shader on `MiniWater` |
| M-18 | Pearl | The newest pearl turns under a finger with a moving highlight and keeps a little momentum | Soft tick when it settles | Tap steps the angle | Same | `rotation3DEffect` with inertia |
| M-19 | Plus welcome | The lighting drops from day to night while the Moon Jelly drifts in and starts to glow | One success haptic | Cross-fade to night | Cross-fade | Lighting interpolation |

Protect these if time or budget forces cuts, in this order: M-01, M-03, M-02, M-07, M-08, M-06, M-09. Cut from the bottom of the table first: M-18, M-17, M-13, M-12.

### 7.2 Hold to pour

The default drink is water. Other drinks use the log sheet.

States: `idle` → `arming` → `pouring` → `logged` or `cancelled`.

| Step | Rule |
|---|---|
| Arm | A press on the water (below the waterline, not on a control) held for 0.25 s without moving more than 10 pt. Moving first means the touch is a scroll. On arm: one light tap, scrolling locks, the pour hint hides. |
| Pour | A stream falls from the top of the screen near the right edge, as S0203 draws, and meets the surface with a small splash; rings pulse at the finger; the quick-add buttons and next-sip card dim to 28 percent; a chip near the finger shows "+{n} ml" over "Release to log". |
| Flow `[sample]` | 50 ml a second for the first 0.5 s, then 120 ml a second. The amount steps in 10 ml. The level, the number, the percent and the pace chip follow live as a preview. |
| Tick | A light tick each 50 ml, slightly stronger as the amount grows. |
| Limit | Stops at 1,000 ml with one firm tap and the chip reads "That is 1 litre. Release to log". The safety limiter still applies to the result. |
| Release | 30 ml or more: log it through the same use case as the quick-add buttons, then M-02's settle and the undo toast. Under 30 ml: cancel silently. |
| Cancel | Sliding the finger above the waterline or onto the bottom chrome changes the chip to "Release to cancel" and reverses the preview. Releasing there logs nothing, with one light tap. A second touch, a system gesture or the app losing focus also cancels. |
| Preview is not data | Nothing is written until release. Widgets, Health and the reef see only the final log. |

Other ways to do the same thing (U-07): the quick-add buttons, the log sheet, and an accessibility custom action on the scene, "Pour", that opens the log sheet. With VoiceOver or Switch Control on, the hold gesture is not offered and the hint reads "Use the buttons below to add a drink".

The hint "Hold the water to pour" shows until the user has poured three times `[sample]`, then stays hidden.

### 7.3 Goal flood

Trigger: the first log of the day that takes the total to the goal or past it. Once per day; later logs that day only update the number.

Sequence (about 2.4 s, then it rests):

1. 0 to 0.6 s: the water rises from its level to the top of the screen; the sky leaves the top.
2. 0.4 to 1.2 s: bubbles burst upward from the bottom; the header gives way to "GOAL REACHED · {time}", the goal number, "millilitres today" and one line about the streak and the new coral.
3. 0.8 to 1.8 s: the new coral grows from the sand (scale from its base with a little overshoot); a soft bloom of light sits behind it; fish gather round it.
4. Rest: "See your reef" (goes to the Reef tab with M-08) and "Done".

Haptic `[sample]`: three transients at 0, 0.18 and 0.36 s with intensity 0.5, 0.7 and 1.0, then a 0.4 s soft decay. Reduce Motion: no rise and no bubbles; the screen cross-fades to the resting state and the coral is simply there. The flood never plays over the too-much-water sheet, which takes priority and has no celebration.

### 7.4 Haptics

All through the existing haptics service (`SipHaptics` `[assumed]`), which already honours the in-app toggle and the system setting.

| Event | Haptic |
|---|---|
| Tap to log | Soft impact; intensity `[sample]` 0.4 plus amount over 1,000, capped at 1.0 |
| Pour arm, pour cancel | Light impact |
| Pour tick | Light transient each 50 ml |
| Pour limit | Rigid impact |
| Dial detent, chip, scrub | Selection |
| Fish settles, scatter | Light impact |
| Goal flood | The three-beat pattern of 7.3 |
| New arrival, Plus welcome | Success |
| Dive arrival | Soft impact at low intensity |
| Splash received | Two light impacts 0.12 s apart |
| Error, limit reached | Warning |

How any of this feels is Unverified until the owner tests on a phone (U-10).

### 7.5 Sound

Droplet on log, as built. Pour: one short loop made by the same kind of script that made the droplet (`scripts/gen_droplet.py` `[assumed]`): filtered noise with a soft resonance, 1 s, loopable. While pouring, its playback rate rises from 0.9 to 1.4 with the amount and its level follows the flow. Stops with a 0.1 s fade. Obeys the Sound toggle and silent mode, never interrupts other audio (ambient session, mix with others `[verify]`). Record its provenance in `docs/ASSETS.md`. Cut it if it does not sound good (D-26).

---
## 8. Screen manifest

### 8.1 How to read it

`Id` is the Sip 2.0 id. `Node` is the node in the Sip 2.0 Figma file. `Image` is under `design/sip2/screens/`. `Replaces` is the screen number in the master prompt's manifest (section 12 there): find the existing view by that `screen.<n>` identifier and keep the identifier. Where one new screen replaces two old ones, both old identifiers resolve to the same view in the stated states. The `behaviour` text for each screen in `design/sip2/screens.json` is part of the spec.

Tiers: **scene** (the water or reef fills the screen), **hybrid** (a page with a small scene element: `MiniWater`, one cached still of the user's reef, or a small live `SceneView` where the notes say live), **sheet** (a system sheet over Today), **plain** (gradient page, white cards, no scene), **camera** (dark camera screen with a result sheet).

A screen is done when it has: the rebuilt view, a Gallery entry and fixture, the variants of 11.2, a passing accessibility audit, a fidelity note with result `match` or `accepted deviation`, and its row in `docs/evidence/sip2/SCREENS.md`.

### 8.2 Screens

#### 01 Onboarding

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0101 | Splash · `23:2798` | `S0101-splash.png` | scene | 01a, 01 | M-15. The static launch screen is the first frame: sky, still water, wordmark, no drop. |
| S0102 | Welcome · `20:1943` | `S0102-welcome.png` | scene | 02 | Live scene at a fixed preview level. The fish and its tag are a demonstration, not user data. One button (D-04). |
| S0103 | Onboarding 1 · Daily goal · `23:3124` | `S0103-onboarding-1-daily-goal.png` | scene | 03 | The number sits on the water as on Today; the card holds the weight stepper and the two chip rows; the goal comes from the goal engine. |
| S0104 | Onboarding 2 · Permissions · `23:3484` | `S0104-onboarding-2-permissions.png` | scene | 13 | Each card raises its own system prompt and shows its granted or denied state. The fish swims in only on a grant. Continue is always enabled. |
| S0105 | Sheet · connect Apple Health · `28:5742` | `S0105-sheet-connect-apple-health.png` | sheet | 73 | Shown before the system Health sheet. The rows are generated from the real request list. |
| S0106 | Onboarding 3 · iCloud sync · `23:3839` | `S0106-onboarding-3-icloud-sync.png` | scene | 14 | Checks the iCloud account state first. "Not now" keeps everything local. |
| S0107 | Onboarding 4 · Plan ready · `23:4175` | `S0107-onboarding-4-plan-ready.png` | scene | 15 | The three checks come from the profile. The chip shows 25 percent of the real goal in ml. |

#### 02 Today

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0201 | Today · morning, 0 percent · `24:3570` | `S0201-today-morning-0-percent.png` | scene | 16 | Waterline at the 40 pt pool. Greeting only before the first log of the day. The card invites the first glass. |
| S0202 | Today · 58 percent, late morning · `8:316` | `S0202-today-58-percent-late-morning.png` | scene | 04 | The reference screen. Layer tree in layers/S0202-today.txt. Sections 6.2, 6.3. |
| S0203 | Today · pouring (hold) · `17:556` | `S0203-today-pouring-hold.png` | scene | 58 | Section 7.2. Layer tree in layers/S0203-today-pouring.txt. |
| S0204 | Today · just logged · `28:3864` | `S0204-today-just-logged.png` | scene | 04b | M-02 resting state: toast above the next-sip card, undo for 10 s reverses the drink, the Health sample and the fish. |
| S0205 | Goal reached · flood · `19:1520` | `S0205-goal-reached-flood.png` | scene | 23, 23a | Section 7.3. A full-screen cover over Today. |
| S0206 | Today · scrolled (dive) · `28:4770` | `S0206-today-scrolled-dive.png` | scene | 56, 57 | M-06. Collapsed header bar, today's mix, the sips list. Rows open the edit sheet. |
| S0207 | Today · night · `18:769` | `S0207-today-night.png` | scene | 17, 55 | Night lighting (6.4). Same layout. The pace chip can read "Quiet until 7 AM"; the card changes to the night message. |
| S0208 | Today · hot day · `28:4183` | `S0208-today-hot-day.png` | scene | 59 | Hot lighting. The goal label shows the raised goal, the chip states the reason, weather attribution is shown (DD-14). |
| S0209 | Today · after a light day · `28:4583` | `S0209-today-after-a-light-day.png` | scene | 75 | Same as S0201 with the light-day card. Wording from the streak engine. No red, no guilt. |
| S0210 | Today · offline · `28:4496` | `S0210-today-offline.png` | scene | 42 | An offline line in a glass capsule under the date. Nothing is disabled. |

#### 03 Logging

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0301 | Log a drink · sheet · `19:1332` | `S0301-log-a-drink-sheet.png` | sheet | 05 | Medium detent so the water shows behind. Kinds scroll sideways. LiveGlass follows the dial. Presets are the user's cups. "Other ways" obeys the feature flags. |
| S0302 | Sheet · edit a drink · `28:5939` | `S0302-sheet-edit-a-drink.png` | sheet | 74 | Opens from a sip row. Save and Delete as drawn. The level behind follows the amount. |
| S0303 | Tilt to pour · `29:6822` | `S0303-tilt-to-pour.png` | scene | 25, 25b | Scene tier with the stream from the top right. The number rides the surface. Slider fallback without motion data or with Reduce Motion. |
| S0304 | Scan bottle · `29:7153` | `S0304-scan-bottle.png` | camera | 26 | Camera tier. The fill and the line use the water gradient. Result sheet below. |
| S0305 | Point at a drink · `29:7190` | `S0305-point-at-a-drink.png` | camera | 49 | Camera tier. Yellow brackets, a guess chip, then a sheet to confirm. Never logs on its own. |
| S0306 | Sheet · Ask Sip · `28:6043` | `S0306-sheet-ask-sip.png` | sheet | 27 | Sheet. Suggestion chips, the receipt card, the text field, one log button. |
| S0307 | Run mode · `29:7228` | `S0307-run-mode.png` | hybrid | 50 | Underwater gradient with still shafts and no creatures, for legibility while moving. |

#### 04 Insights

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0401 | Insights · week · `20:2270` | `S0401-insights-week.png` | plain | 06 | WaterColumn for each day, a coral dot on goal days, two stat cards, one insight card, the reef banner card. |
| S0402 | Insights · first day · `30:7477` | `S0402-insights-first-day.png` | plain | 79 | Empty columns, one message, one button. No fake data. |
| S0403 | Day · `30:7234` | `S0403-day.png` | plain | 18 | A step-area chart of the counted total through the day, then the sips list and an Add button. |
| S0404 | Month · `30:7302` | `S0404-month.png` | plain | 19 | Day cells as small glasses filled to their percent; goal days solid. Tapping a day opens S0403. |
| S0405 | Weekly recap · `29:7261` | `S0405-weekly-recap.png` | scene | 07 | Scene tier, underwater, as a short story page. Share and Next. |
| S0406 | Your year · `29:7381` | `S0406-your-year.png` | scene | 33 | Scene tier. One number, one comparison, two stat cards, two buttons. |
| S0407 | Year in the reef · `29:7451` | `S0407-year-in-the-reef.png` | scene | 62 | Scene tier. The reef is rebuilt for the chosen month from the reef engine's history; the card scrubs months. |
| S0408 | Thirst forecast · `30:7426` | `S0408-thirst-forecast.png` | plain | 21 | The curve with a warm band, the factor list with real icons (no placeholder dots, F-04), weather attribution. |
| S0409 | Sheet · energy check-in · `28:5541` | `S0409-sheet-energy-check-in.png` | sheet | 22 | Sheet with five chips and two buttons. |
| S0410 | Search · `27:4617` | `S0410-search.png` | plain | 35 | Not a pushed screen in the app (DD-09). It shows the style of the search results list inside Insights. |

#### 05 Reef

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0501 | Reef · Lagoon, level 4 · `6:34` | `S0501-reef-lagoon-level-4.png` | scene | 08 | The reference reef. Layer tree in layers/S0501-reef.txt. One chip, two tool buttons, tags only when something happens. |
| S0502 | Reef · night · `18:1171` | `S0502-reef-night.png` | scene | 65 | Reef-night lighting. Also the base of the Night reef theme. |
| S0503 | Reef · swim (no chrome) · `30:7520` | `S0503-reef-swim-no-chrome.png` | scene | 08b | M-14. No chrome and no tab bar; a hint capsule on first use. |
| S0504 | Reef · first day · `30:8085` | `S0504-reef-first-day.png` | scene | 80 | One coral, the egg, a glass card with one button. The egg wobbles on tap. |
| S0505 | Reefdex · `21:2309` | `S0505-reefdex.png` | scene | 31 | Stays underwater. Three columns of dark-glass tiles; found species move in their tile, the rest are silhouettes. |
| S0506 | Species · Blue Tang · `21:2455` | `S0506-species-blue-tang.png` | scene | G-05 | Zoom transition from the tile. The fish follows a finger. Facts come from the user's history. |
| S0507 | Reef themes · `30:7937` | `S0507-reef-themes.png` | hybrid | 32 | Hybrid with a small live scene in the preview card over the underwater gradient. Theme rows; Plus marks from entitlement state. |

#### 06 Duo

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0601 | Duo · you and Maya · `24:3883` | `S0601-duo-you-and-maya.png` | hybrid | 28 | Hybrid: two MiniWater glasses at their own levels, a pearl between, one primary button, the challenge card, the privacy line. |
| S0602 | Duo · empty · `31:8337` | `S0602-duo-empty.png` | hybrid | 81 | One filled glass and one dashed empty slot. One button. |
| S0603 | Duo · invite · `31:8011` | `S0603-duo-invite.png` | plain | 29 | Code card, QR, share button. Uses the built pairing flow unchanged. |
| S0604 | Duo · challenges · `31:8032` | `S0604-duo-challenges.png` | plain | 30 | Featured card with a banner gradient, then challenge rows with Join. |
| S0605 | Duo · offline · `31:8111` | `S0605-duo-offline.png` | hybrid | 78 | An offline capsule under the title; the partner glass dims with "Last seen"; the splash button is disabled. |
| S0606 | Sheet · Maya splashed you · `28:5646` | `S0606-sheet-maya-splashed-you.png` | sheet | 60 | Sheet with the avatar, a title, one line and two buttons. M-17 plays before it rises. |
| S0607 | Pearls · `30:8507` | `S0607-pearls.png` | scene | 61 | Scene tier, deep gradient. M-18 on the newest pearl; a grid of earned and locked pearls. |

#### 07 You and settings

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0701 | You · `20:2406` | `S0701-you.png` | hybrid | 10 | Hybrid: the banner is one cached still of the user's reef, not a running scene. Three stat cards, two list cards. |
| S0702 | Settings · `27:3864` | `S0702-settings.png` | plain | 11 | Plain template. Appearance uses Segmented and drives 4.2. |
| S0703 | Goal and body · `27:4378` | `S0703-goal-and-body.png` | plain | 52 | Plain template with the goal number card on top. |
| S0704 | How your goal works · `27:4425` | `S0704-how-your-goal-works.png` | plain | 70 | Plain template. Lines come from the goal engine's breakdown. |
| S0705 | How drinks count · `27:4477` | `S0705-how-drinks-count.png` | plain | 71 | Plain template. Factors come from the hydration catalog; the sample note stays. |
| S0706 | Reminders · `27:4267` | `S0706-reminders.png` | plain | 51 | Plain template. |
| S0707 | Nudge limits · `27:4327` | `S0707-nudge-limits.png` | plain | 76 | Plain template. |
| S0708 | Rhythm · `27:4548` | `S0708-rhythm.png` | plain | 20 | Plain template. Rows come from the reminder planner. |
| S0709 | Drinks and cups · `27:3951` | `S0709-drinks-and-cups.png` | plain | 09 | Plain template. Stars mark favourites. |
| S0710 | Edit drink · `27:4674` | `S0710-edit-drink.png` | plain | 36 | Plain template. Colour swatches, steppers, destructive row. |
| S0711 | Units · `27:4016` | `S0711-units.png` | plain | 37 | Plain template. |
| S0712 | Shortcuts and Siri · `27:4056` | `S0712-shortcuts-and-siri.png` | plain | 38 | Plain template. |
| S0713 | Privacy and data · `27:4112` | `S0713-privacy-and-data.png` | plain | 39 | Plain template. Export and delete rows as built. |
| S0714 | Privacy at a glance · `27:4170` | `S0714-privacy-at-a-glance.png` | plain | 72 | Plain template. Lines are generated from the real data inventory. |
| S0715 | Help and feedback · `27:4219` | `S0715-help-and-feedback.png` | plain | 40 | Plain template. |

#### 08 Plus and sharing

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0801 | Sip Plus · paywall · `21:2516` | `S0801-sip-plus-paywall.png` | scene | 12 | Scene tier on the reef-night lighting with a bottom veil for legibility. Wording from StoreKit (4.10). Particles keep clear of the text (DD-11). |
| S0802 | Plus · welcome · `30:8557` | `S0802-plus-welcome.png` | scene | 54 | M-19. Feature list, one button. |
| S0803 | Share · streak card · `21:3035` | `S0803-share-streak-card.png` | hybrid | 34 | Hybrid: the card is a still render of the user's reef. Two Segmented controls. Render sizes as built. |

#### 09 Care and safety

| Id | Screen · node | Image | Tier | Replaces | Build notes |
|---|---|---|---|---|---|
| S0901 | Sheet · streak at risk · `28:5262` | `S0901-sheet-streak-at-risk.png` | sheet | 24 | Sheet. The amounts and time come from the streak engine. One calm notification a day at most (D-06). |
| S0902 | Sheet · too much water · `28:5437` | `S0902-sheet-too-much-water.png` | sheet | 69 | Sheet. Plain and still: no animation, no celebration, no sound. Takes priority over the flood. |
| S0903 | Sheet · delete everything · `28:5846` | `S0903-sheet-delete-everything.png` | sheet | 53 | Sheet. Export first, destructive button in the danger colour, Cancel. |

### 8.3 Surfaces outside the app

One board in Figma (node `31:8471`), cropped into `design/sip2/surfaces/`. Every surface shows the same total and the same level as the app. They cannot animate freely, so they use the number content transition and still art. None runs the scene engine: they use `MiniWater` and at most two still fish from the user's reef.

| Surface | Image | Size (pt) | Replaces | Build notes |
|---|---|---|---|---|
| Widget small · water | `widget-small-water.png` | 170 by 170 | 45, 46 | Number over a MiniWater fill at the real level; one still fish. |
| Widget small · reef | `widget-small-reef.png` | 170 by 170 | 46 | A still slice of the reef with the day's fish count. |
| Widget medium | `widget-medium.png` | 364 by 170 | 46 | Number, MiniWater, percent and next sip, two interactive buttons. |
| Lock Screen | `lock-screen.png` | 364 by 170 | 44 | Circular percent with a level fill; rectangular with total, goal and next sip. |
| Live Activity | `live-activity.png` | 364 by 124 | 44, 45 | Total, percent and next sip, a progress bar, one add button. |
| Notification | `notification.png` | 364 by 150 | 43 | Title, one line with the numbers, three actions. |
| Control · add a glass | `control-add-a-glass.png` | 76 by 76 | 46 | One-tap control. |
| Control · pour | `control-pour.png` | 164 by 76 | 46 | Opens tilt to pour. |
| Island compact | `island-compact.png` | 230 by 38 | 45 | Drop and percent. |
| Island expanded | `island-expanded.png` | 364 by 160 | 45 | Total, percent, bar, two buttons. |
| Watch app | `watch-app.png` | 198 by 242 | 48 | A round MiniWater with the total over it and two buttons. |
| Watch complication | `watch-complication.png` | 90 by 90 | 48 | Circular level fill with the percent. |
| StandBy | `standby.png` | 844 by 390 | 47 | Large total over a wide MiniWater with next sip. |

Rules: gating of widgets and Watch stays as decided in D-03. Widgets keep their placeholder, privacy and reload behaviour (master G-17). The Live Activity start rules of D-10 do not change. Check each family in light, dark, tinted and clear Home Screen styles `[verify]`: in tinted and clear modes the water becomes a single-tone fill with the number still readable.

### 8.4 Old screens without a new design

| Old screen | Name | Rule |
|---|---|---|
| 41 | Smart bottle | Debug only (D-08). No design. Apply plain-tier tokens. |
| 77 | Watch and iPhone differ | No design. Apply plain-tier tokens and components; layout unchanged. |
| 63 | Log a drink, dark | No dark design. Dark variant of S0301 from the dark token rules. |
| 64 | Insights, dark | No dark design. Dark variant of S0401 from the dark token rules. |
| 66 | You, dark | No dark design. Dark variant of S0701 from the dark token rules. |
| 67 | Day, dark | No dark design. Dark variant of S0403 from the dark token rules. |
| 68 | Help, dark | No dark design. Dark variant of S0715 from the dark token rules. |

---

## 9. Accessibility, dark appearance, text size

The master prompt's section 14 stays in force. These are the additions the new design needs.

### 9.1 Contrast on the scene (U-08)

The scene is busy and its colours move with the time of day, so token contrast tests are not enough.

- Any text or icon under 24 pt that sits directly on the sky, water or reef goes in a glass capsule or gets a local scrim, unless its measured contrast is 4.5:1 or better in every lighting state. This applies to the pour hint, the footers on the onboarding screens, the goal label, the scale label and the paywall's small lines. It is an accepted deviation from the mock (DD-12); cite it as `A2-01` in fidelity notes.
- Large text (24 pt and up) on the scene needs 3:1.
- Measure, do not estimate: `scripts/contrast_probe.py` (you write it in U1) takes a Gallery screenshot and a list of text boxes exported by a debug overlay, samples the pixels behind each box, and reports the worst contrast per label. Run it for day, hot day, dawn, dusk and night. It fails the build below the limits.
- The hero number changes from `ink` to white as the water covers it (6.3). Test the changeover: at no level may the number drop under 3:1.

### 9.2 VoiceOver and other input

- The scene is one element on Today: label "Water level", value "{total} of {goal} millilitres, {percent} percent, {pace}". Fish, bubbles and plants are hidden from accessibility there.
- On Reef the existing VoiceOver contract stays (species as elements, counts, the arrival status).
- Hold to pour, drag to pan, scrub, tilt and the pearl each have a button or custom action (U-07).
- Reef swim never hides the tab bar while VoiceOver, Switch Control or Voice Control is on.
- All targets are 44 pt or more. The quick-add buttons, chips and the back button already are in the design; check the tool buttons on Reef and the close buttons.

### 9.3 Dark appearance (ND-03)

- Scene screens ignore the colour scheme for their art and follow 4.2. Their chrome follows the lighting as S0202 and S0207 draw it, whatever the scheme.
- Plain and hybrid screens follow the colour scheme. Dark values `[derived]`: keep the existing dark values of each semantic colour. If the app has none for a new token, use page #0B1220, card #162036, soft card #1B2740, primary text white, secondary white at 62 percent, divider white at 10 percent, action #7FB0FF `[sample]`. Icon tiles keep the accent at 20 percent behind a lightened accent.
- Sheets over the scene follow the colour scheme for their own surface.
- The old dark designs in the first Figma file (screens 63, 64, 66, 67, 68) show the intent for layout. Apply the new shapes and type to them.
- The contrast unit test over all text and background token pairs must pass in light, dark and Increase Contrast.

### 9.4 Text size and small screens (ND-04)

- The hero number shrinks to fit its width before it wraps (never below 60 percent `[sample]`), then the unit moves under it.
- At accessibility text sizes `[derived]`: Today becomes a column. The scene keeps the top third as a still band showing the level, and below it sit the percent and amount to go, the pace line, the next-sip card and three full-width quick-add buttons. Hold to pour is not offered; the hint is hidden.
- On the smallest supported phone the waterline range shrinks with the screen (6.3) and the next-sip card may drop its subtitle. Nothing overlaps and nothing sits under the tab bar.
- Lists, sheets and cards grow with text. No fixed heights on anything that holds text.

### 9.5 Motion and transparency settings

Reduce Motion: the column in 7.1. Reduce Transparency and Increase Contrast: glass becomes solid (5.4). Low Power Mode and a serious thermal state: 30 frames a second, no shaders, no gyroscope, no particles beyond bubbles. A missing Metal device: shader effects off, flat fallbacks.

---

## 10. Performance

Measure and report. Do not claim a number you did not produce. The master prompt's budgets (10.4, 16.4) stay; these are added.

| Metric | Target | How | Where proved |
|---|---|---|---|
| Today and Reef frame pacing | 60 frames a second with up to 24 animated creatures; 120 where the display offers it | Signposts around the frame; Instruments Animation Hitches | Phone (owner) |
| Scene draw time per frame | Under 6 ms on the simulator's release build as a proxy `[assumed]` | Signpost intervals over a scripted 30 s run | Simulator |
| Static layer cache | Redrawn only on size, lighting step or reef change | Counter in a debug overlay; a test asserts zero redraws over 10 s at rest | Simulator |
| Art memory | Resolved art and caches under 40 MB `[assumed]` | Instruments Allocations | Phone (owner) |
| Idle cost | No frames drawn while no scene is visible | A test asserts the timeline is paused on Insights, on You, in the background and under a full cover | Simulator |
| Log latency | Tap to updated number under 100 ms, as before | Existing timing test | Simulator |
| Launch | No slower than before the upgrade by more than 10 percent | `XCTApplicationLaunchMetric` `[verify]` before and after | Simulator, then phone |
| Shader cost | Ripple and shimmer never active at the same time as the flood particles | Code review and a test on the effect coordinator | Simulator |

Level of detail: above 24 creatures, far ones stop animating layers and move as whole sprites; above 40 `[sample]`, far ones are drawn at half rate. Record the thresholds you settle on.

---

## 11. Testing and evidence

The master prompt's section 16 stays. These are the additions.

### 11.1 Unit and snapshot tests

- `SceneLayout`: the vectors of 6.3; the pinning rule; other screen sizes keep the goal line under the date and the empty line above the tab bar.
- `LightingClock`: each band, both blends, the Appearance override, the hot-day flag; interpolation never produces a colour outside its two ends.
- Pour model: flow curve, 10 ml steps, tick count for an amount, the 1,000 ml stop, cancel under 30 ml, cancel by sliding out, no write before release.
- `ReefWorld`: same seed and state give the same positions after the same steps; pausing stops stepping; a species with no art and no fallback fails.
- Art: every file in `design/sip2/art/manifest.json` renders through the chosen route and matches its `reference` image within a small tolerance (mean difference under 2 percent `[sample]`); every layered species has the layers the manifest lists.
- Paywall wording: the three rows of 4.10 from StoreKit test products.
- Contrast: the token pair test, plus `contrast_probe.py` over the scene screens (9.1).

### 11.2 Gallery

- Add every id of section 8 as a fixture name, so `-SipFixture S0203` shows that state. The catalog test reads `design/sip2/screens.json` and fails if an id has no entry.
- Variants: scene and sheet screens in day and night lighting and at the largest text size. Plain, hybrid and camera screens in light, dark and the largest text size. Today (S0202), Reef (S0501), the log sheet (S0301) and Settings (S0702) also on the smallest and largest phone simulators installed.
- Use the fixed time and lighting arguments (6.5) so two runs give the same image.
- Moments: three to six stills each for M-01 to M-19 plus the Reduce Motion still, in `docs/evidence/sip2/motion/`. Stills do not prove feel.
- Design-system pages: colour, type, glass on day and night scenes, each component of 5.5, the five lightings, the two derived themes, the pinning rule at 85, 92 and 100 percent.

### 11.3 Fidelity notes

One file per screen in `docs/evidence/sip2/fidelity/<id>.md`, comparing the Gallery light or day screenshot on the simulator whose screen is 402 by 874 points `[verify]` (or the nearest, stated) with the pack image.

```
Screen: S0202 Today (node 8:316, replaces 04)
Compared: Gallery day screenshot with design/sip2/screens/S0202-today-58-percent-late-morning.png
Checked: layout, spacing, type, colour, copy, icons, glass, safe areas
Deviations: DD-02 native tab bar; DD-05 fish from the real reef; A2-01 pour hint in a capsule
Result: accepted deviation
```

Chrome and text positions match within 2 pt. Scene art is checked for layer order, palette and proportion, not for where each fish is. `accepted deviation` must cite ids from 3.3, 3.4 or 9.1. `fail` blocks the Gate. A model comparing two images is a judgement: the result stays Partially verified until the owner has looked at the Gallery at Gates B and C.

### 11.4 UI tests

Hold to pour logs the shown amount (`press(forDuration:)` `[verify]`); sliding out cancels; a vertical drag still scrolls; quick add and undo still work; the tab bar has four tabs and no search; pulling down in Insights shows search; every pushed screen hides the tab bar and no row sits under it; the flood shows once per day; the accessibility audit passes on every screen of section 8.

### 11.5 Evidence script

Extend `scripts/evidence.py` `[assumed]` with a `--sip2` mode that reads `design/sip2/screens.json` and writes `docs/evidence/sip2/SCREENS.md` with one row per id and the same status rules as before. `scripts/verify.sh full` runs both modes.

---

## 12. Milestones and Gates

Every row is a task. Agents are the subagents the repo already has (`.claude/agents/`); if a name here does not exist, use the closest and note it. Every milestone ends with a read-only review in a fresh context, a `scripts/verify.sh full` run by the verifier, and a merge.

### U0 Audit, baseline, spikes (Gate A)

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU0.01 | Read this file, the master prompt's sections 2, 7, 9, 10, 16 and `STATUS.md`. Run `scripts/verify.sh full` on `main` before changing anything | orchestrator | fable high | Baseline result saved to `docs/evidence/sip2/baseline.txt`; any failure listed, not fixed silently |
| TU0.02 | Audit the code: packages, the tab and navigation set-up, the vessel, the reef renderer, tokens, components, haptics, Gallery, evidence scripts. Map every name this file assumes | orchestrator | fable high | `docs/UPGRADE_AUDIT.md` with the mapping table, the files that will change per milestone, and risks |
| TU0.03 | Check the pack: every image and art file in `screens.json` and `manifest.json` exists; record the Figma MCP connection state | test-engineer | sonnet medium | A script result in the audit |
| TU0.04 | Status of the fix prompt: which of F-01 to F-06 are done. F-01 to F-03 are rebuilt by this upgrade; F-04 to F-06 are scheduled in U5 if open | orchestrator | fable high | Table in the audit |
| TU0.05 | SP-U1 Scene budget: a throwaway scene with the wave, five shafts, cached static layers and 24 animated layered fish | motion-engineer | opus xhigh | Draw time per frame over a 30 s scripted run; pass under 6 ms on the simulator, or a written plan to get there |
| TU0.06 | SP-U2 Art route: load the Blue Tang by route A; if its render does not match the reference, try route B (4.7) | motion-engineer | opus high | The chosen route, with the comparison images, in `DECISIONS.md` |
| TU0.07 | SP-U3 Pour and scroll: prove the long press arms pouring, a drag scrolls, and neither steals the other | ui-engineer | opus high | A UI test for each of the three cases |
| TU0.08 | SP-U4 Glass legibility: tinted system glass over the brightest and darkest scene areas | ui-engineer | sonnet high | Measured contrast for each recipe; tint values recorded |
| TU0.09 | Add D-16 (changed) and D-17 to D-27 to `DECISIONS.md`; write the plan for U1 to U7 into `STATUS.md` | orchestrator | fable high | Files updated |

Gate A report: the audit, the four spike results, anything in this file that does not fit the real code, and your recommendation for each. Stop.

### U1 Design system 2.0 and the scene engine

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU1.01 | Tokens: colours, type, shape, glass (5.1 to 5.4) mapped onto the existing semantic names; contrast test updated | ui-engineer | sonnet high | Token Gallery pages; contrast test green in light, dark, Increase Contrast |
| TU1.02 | Components of 5.5, each with its Gallery page and audit | ui-engineer | sonnet high | All states rendered; audits pass |
| TU1.03 | Art through the chosen route for all sixteen assets; `ArtStore`; the species registry and fallback (4.8) | motion-engineer | opus high | Art match test green; registry test green |
| TU1.04 | `SceneLayout`, `SceneLighting`, `LightingClock` with their tests | motion-engineer | opus high | Tests of 11.1 green |
| TU1.05 | `ReefWorld`: build from the reef engine state, simulation, pause rules, fixed-time mode | motion-engineer | opus xhigh | Determinism and pause tests green |
| TU1.06 | `SceneView`: all layers, static cache, creature animation (6.6), keep-clear boxes, camera | motion-engineer | opus xhigh | Gallery shows the five lightings at surface and garden cameras; budget test green |
| TU1.07 | Tab bar and navigation chrome (4.4, 4.5): four tabs, search moved into Insights, pushed screens hide the bar, bottom edge effect | ui-engineer | sonnet high | UI tests of 11.4 for tabs, search and pushed screens green |
| TU1.08 | `scripts/contrast_probe.py` and the debug overlay that exports text boxes | test-engineer | sonnet high | Runs on the Gallery scene pages |
| TU1.09 | Gallery and evidence plumbing (11.2, 11.5) | test-engineer | sonnet medium | `--sip2` mode writes the table with every id Incomplete |

Exit: `verify.sh full` passes; the old vessel and reef renderer still drive the app (nothing user-facing has changed except the tab bar).

### U2 Today (Gate B)

Screens: S0201 to S0210, S0301, S0302.

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU2.01 | Today on the scene engine: header, goal line, hero number and label, pace chip, next-sip card, quick add, hint (S0202) | ui-engineer | opus high | Fidelity note; audit; contrast probe in all lightings |
| TU2.02 | States: morning at zero, night, hot day, light day, offline (S0201, S0207 to S0210) and the pinning rule (6.3) | ui-engineer | sonnet high | Each state in the Gallery with evidence |
| TU2.03 | M-01 living surface and M-02 tap to log with the undo toast (S0204) | motion-engineer | opus xhigh | Motion stills; Reduce Motion still; log latency test green |
| TU2.04 | M-03 hold to pour (7.2) with haptics and the optional sound (S0203) | motion-engineer | opus xhigh | Pour unit tests and UI tests green |
| TU2.05 | M-06 scroll to dive with today's mix and sips (S0206) | ui-engineer | opus high | UI test: collapse and restore; no content under the tab bar |
| TU2.06 | M-07 goal flood (7.3) and M-04 fish arrive (S0205) | motion-engineer | opus high | Once-per-day test; stills; Reduce Motion still |
| TU2.07 | Log sheet and edit sheet (S0301, S0302): kinds, live glass, dial with detents, presets, other ways | ui-engineer | sonnet high | Evidence for both; dial haptic test |
| TU2.08 | Text size and small-screen layouts for Today (9.4) | ui-engineer | sonnet high | Gallery at the largest text size and on the smallest phone |
| TU2.09 | Remove the old vessel from Today once the above pass (4.6) | ui-engineer | sonnet medium | No reference to the old vessel in the Today module |

Gate B report, then stop. This Gate is about feel, which only the owner can judge. Put in `OWNER_TODO.md` the exact steps to install the build on a phone and what to try: the surface at rest, a tap, a pour of about 300 ml, cancel a pour, scroll to dive, reach the goal, do it all again with Reduce Motion on, and once in Low Power Mode. List every `[derived]` rule shown so far for approval.

### U3 Reef

Screens: S0501 to S0507.

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU3.01 | Reef on the shared world and scene engine with its chrome: chip, tools, tags (S0501, S0502) | ui-engineer | opus high | Evidence; a test proves Today and Reef read the same world |
| TU3.02 | M-08 dive in, M-09 schooling, M-10 tap a fish, M-13 look around, M-14 reef swim (S0503) | motion-engineer | opus xhigh | Stills and fallbacks for each; budget test green on Reef |
| TU3.03 | Reef first day and M-11 new arrival (S0504) | ui-engineer | sonnet high | Evidence |
| TU3.04 | Reefdex and the species screen with the zoom transition (S0505, S0506) | ui-engineer | opus high | Evidence; fallback species render in tiles |
| TU3.05 | Reef themes with a live preview and the two derived themes (S0507) | ui-engineer | sonnet high | Evidence; themes listed for approval |
| TU3.06 | Remove the old reef renderer (4.6) | motion-engineer | opus high | No reference left; all reef tests green |

### U4 Onboarding, Plus, Duo, stories, capture, care

Screens: S0101 to S0107, S0303 to S0307, S0405 to S0407, S0409, S0601 to S0607, S0801 to S0803, S0901 to S0903.

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU4.01 | Splash and M-15; the static launch screen matches its first frame (S0101) | motion-engineer | opus high | Stills; launch metric not worse |
| TU4.02 | Welcome, goal, permissions, Health sheet, iCloud, plan (S0102 to S0107) | ui-engineer | sonnet high | Evidence; onboarding resume test still green |
| TU4.03 | Paywall and Plus welcome with StoreKit wording (4.10) and M-19 (S0801, S0802) | platform-engineer | opus high | Wording tests; evidence; every StoreKit state still reachable |
| TU4.04 | Duo, empty, invite, challenges, offline, splash sheet, pearls with M-17 and M-18 (S0601 to S0607) | ui-engineer | sonnet high | Evidence; Duo privacy tests untouched and green |
| TU4.05 | Weekly recap, your year, year in the reef, share card (S0405 to S0407, S0803) | ui-engineer | sonnet high | Evidence; share render sizes unchanged |
| TU4.06 | Tilt to pour, scan bottle, point at a drink, Ask Sip, run mode, energy check-in (S0303 to S0307, S0409) | ui-engineer | sonnet high | Evidence; fallbacks (slider, manual) still work |
| TU4.07 | Streak at risk, too much water, delete everything (S0901 to S0903). The safety sheet stays still and plain | ui-engineer | sonnet high | Evidence; safety tests untouched and green |

### U5 Plain tier (Gate C)

Screens: S0401 to S0404, S0408, S0410, S0701 to S0715, and section 8.4.

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU5.01 | Insights week, first day, day, month, forecast with M-16; search results in the new list style (S0401 to S0404, S0408, S0410) | ui-engineer | sonnet high | Evidence; chart accessibility descriptors intact |
| TU5.02 | You with the reef banner as one cached still (S0701) | ui-engineer | sonnet high | Evidence |
| TU5.03 | Settings and its fourteen sub-screens from the list template (S0702 to S0715) | ui-engineer | sonnet medium | Evidence for each |
| TU5.04 | Dark appearance of every plain, hybrid and camera screen (9.3) and the old dark screens of 8.4 | ui-engineer | sonnet high | Dark screenshots and audits; contrast test green |
| TU5.05 | Old screens 41 and 77 with the new tokens; open items F-04 to F-06 of the fix prompt | ui-engineer | sonnet medium | Evidence; F items closed with proof |
| TU5.06 | Copy audit of everything changed against the voice rules | copy-auditor | sonnet medium | Report saved; findings fixed |

Gate C report: all 69 ids and section 8.4 with their status, the fallback species list, every derived rule, cuts made for budget. Stop.

### U6 Surfaces

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU6.01 | `MiniWater` in widgets: small water, small reef, medium interactive, Lock Screen families, StandBy; tinted and clear styles | platform-engineer | opus high | Previews saved for each family and style; widget memory unchanged or lower |
| TU6.02 | Live Activity, Dynamic Island compact and expanded, the notification with actions, Control Center controls | platform-engineer | opus high | Previews saved; intents still log through the shared path |
| TU6.03 | Watch app and complication | platform-engineer | opus high | Watch simulator screenshots; the total matches the phone fixture |

### U7 Polish and proof (Gate D)

| Id | Task | Agent | Model, effort | Done when |
|---|---|---|---|---|
| TU7.01 | Every moment's Reduce Motion, Low Power and no-Metal fallback checked | motion-engineer | opus high | A fallback still for each of M-01 to M-19 |
| TU7.02 | Performance pass against section 10; level of detail tuned | motion-engineer | opus xhigh | `docs/evidence/sip2/perf.md` complete; unmet targets disclosed |
| TU7.03 | Accessibility pass: contrast probe on every scene screen in five lightings, VoiceOver walk of Today, Reef, the log sheet and onboarding, largest text size sweep | ui-engineer | sonnet high | Reports saved; failures fixed or listed |
| TU7.04 | Dead code and assets removed: old vessel, old renderer, unused colours, unused images | ui-engineer | sonnet medium | Diff reviewed; app size before and after recorded |
| TU7.05 | Security and privacy check of what changed: nothing new leaves the device, pour preview writes nothing, sound and motion use no new permissions | security-reviewer | opus high | Short report saved |
| TU7.06 | Whole-upgrade review in a fresh context: contradictions with the master prompt, claims without evidence, scope creep. Stop when further change gives no real benefit | reviewer | fable high | Ranked findings; fixes applied by the owning agents |

Gate D report in the final format of section 14. Stop.

---

## 13. Models and effort

Same principles as the master prompt (section 19). For this upgrade:

| Work | Model, effort | Why |
|---|---|---|
| Orchestration, audit, decisions, Gate reports | fable high | Judgement over a large existing codebase |
| Review in a fresh read-only context | fable high (opus high if fable is not on the plan) | The author never reviews its own work |
| Scene engine, world simulation, frame budget, pour gesture, shaders | opus xhigh | Performance and gesture conflicts hide here |
| Lighting, layout maths, art route, Reef and Today screens, flood | opus high | Craft with exact rules |
| StoreKit wording, widgets, Live Activity, Watch | opus high | Platform edge cases `[verify]` |
| Standard scene, hybrid and sheet screens | sonnet high | Well specified by the pack |
| Plain list screens, cleanup | sonnet medium | Template work |
| Tests, Gallery, evidence, verification runs | sonnet medium | Specified procedures |
| Renames, formatting | haiku low | No judgement |

After two failed fix cycles on one defect raise the effort one level; after a third, move up one model. Record every change in `STATUS.md`. Do not run more than three subagents at once, and use `/compact` between milestones.

---

## 14. Reporting and done

### 14.1 Done means

- Every id in section 8.2 and every row of 8.3 and 8.4 is Implemented and verified, or an accepted deviation with a cited id.
- `scripts/verify.sh full` passes, including the `--sip2` evidence mode.
- No engine, persistence, sync, purchase, privacy or safety test was deleted, skipped or weakened. Say how many tests existed before and after.
- Every unmet budget, every cut effect, every `[derived]` rule, every `[sample]` value and every item that needs a real phone is listed.
- The old vessel and old reef renderer are gone.

### 14.2 Final report

```
# Sip upgrade 02 report · <date> · commit <short hash>
## In three lines
## Screens (counts by status, then every row that is not Implemented and verified)
## Moments M-01 to M-19 (built, simplified, cut; with the reason)
## Measurements (actual against the section 10 targets)
## Derived rules awaiting approval
## Sample values in force
## Species on the fallback (art pending)
## Unverified until tested on a phone
## Tests before and after; anything skipped
## Open defects and risks
## Owner steps in order
```

Each item is exactly one of: Implemented and verified, Partially verified, Unverified, Incomplete, Blocked, Not applicable. A passing build is not proof that it feels right.

---

## 15. Owner-only steps

| When | Step |
|---|---|
| Before kickoff | Put this file and the pack in place (0.2). Decide whether the open fix prompt items should be done first; if unsure, let U0 report. |
| Gate A | Read the audit. Confirm D-17 to D-27, especially the art route and the dark rule. |
| Gate B | Install the build on a phone. Try the list in `OWNER_TODO.md`. Judge the surface, the tap, the pour, the flood, and the haptics. Say what feels wrong in plain words; the agent tunes the `[sample]` values. Approve or change the pinning rule and the dawn and dusk skies. |
| Gate C | Walk every screen in the Gallery in light and dark. Approve the derived dark values, the large-text Today, and the two derived themes. |
| Any time | Decide the art for the eleven fallback species and the found Sea Turtle: have them drawn in the same style and delivered as SVG sets in the format of Appendix B, or ship with the fallback. |
| Before release | A dietitian or doctor reviews the drink factors, the goal constants and the too-much-water limit (they are still samples). Set the real prices and any free trial in App Store Connect. Measure frame pacing, memory and energy on a phone with Instruments. Listen to the sounds. Test the widgets and Live Activity on a locked phone. |

---

## Appendix A. Pack contents

- top level: `README.md`, `screens.json`, `tokens.json`
- `art/` (2): `contact-sheet.png`, `manifest.json`
- `art/reference/` (16): one 3x PNG per asset, named `<name>@3x.png`
- `art/scenery/` (11): `anemone.svg`, `brain.svg`, `bubble.svg`, `kelp.svg`, `rock.svg`, `sea-fan.svg`, `staghorn-gold.svg`, `staghorn-pink.svg`, `starfish.svg`, `table.svg`, `tube-sponge.svg`
- `art/species/` (5): `blue-tang.svg`, `clown-fish.svg`, `golden-koi.svg`, `moon-jelly.svg`, `sea-turtle.svg`
- `art/species/layers/` (25): one file per layer, named `<species>.<layer>.svg`
- `layers/` (18): `S0201-today-morning.txt`, `S0202-today.txt`, `S0203-today-pouring.txt`, `S0204-just-logged.txt`, `S0205-goal-reached.txt`, `S0206-today-dive.txt`, `S0207-today-night.txt`, `S0208-today-hot.txt`, `S0301-log-sheet.txt`, `S0401-insights.txt`, `S0501-reef.txt`, `S0502-reef-night.txt`, `S0601-duo.txt`, `S0701-you.txt`, `S0702-settings.txt`, `S0706-reminders.txt`, `S0801-paywall.txt`, `tab-bar.txt`
- `overview/` (9): `01-onboarding.jpg`, `02-today.jpg`, `03-logging.jpg`, `04-insights.jpg`, `05-reef.jpg`, `06-duo.jpg`, `07-you-and-settings.jpg`, `08-plus-and-sharing.jpg`, `09-care-and-safety.jpg`
- `screens/` (69): the files named in section 8.2
- `surfaces/` (14): `board.png`, `control-add-a-glass.png`, `control-pour.png`, `island-compact.png`, `island-expanded.png`, `live-activity.png`, `lock-screen.png`, `notification.png`, `standby.png`, `watch-app.png`, `watch-complication.png`, `widget-medium.png`, `widget-small-reef.png`, `widget-small-water.png`

## Appendix B. Art format

`design/sip2/art/manifest.json` lists every asset: file, view box, the Figma component it came from, a reference render, and for species the layers, pivots, sizes and kind of motion.

Species are stored two ways. `art/species/<name>.svg` is the whole creature with one `<g id="...">` per layer in paint order. `art/species/layers/<name>.<layer>.svg` is each layer alone in the same view box, so stacking them in manifest order gives the whole creature back.

| Species | Layers in paint order | Pivots (view-box points) | Faces |
|---|---|---|---|
| Blue Tang (`blue-tang`) | fin-top, fin-bottom, tail, body, fin-side, eye, mouth | tail at 40, 65, fin-side at 151, 73 | right |
| Clown Fish (`clown-fish`) | fin-top, fin-bottom, tail, body, fin-side, eye, mouth | tail at 42, 66, fin-side at 138, 76 | right |
| Golden Koi (`golden-koi`) | tail, fin-top, fin-bottom, body, fin-side, eye, mouth | tail at 72, 61, fin-side at 198, 74 | right |
| Moon Jelly (`moon-jelly`) | tentacles, frill, bell | bell at 75, 45, tentacles at 75, 80 | up |
| Sea Turtle (silhouette only) (`sea-turtle`) | body | none | right |

Scenery files are single pictures anchored at their bottom centre (bubble and starfish at their centre):

`staghorn-pink` (120 by 156), `staghorn-gold` (120 by 156), `brain` (150 by 96), `sea-fan` (150 by 170), `tube-sponge` (110 by 130), `table` (170 by 110), `anemone` (140 by 100), `kelp` (90 by 300), `rock` (220 by 120), `starfish` (44 by 44), `bubble` (24 by 24).

SVG features the files use, which route B must support and nothing more: elements `circle`, `clipPath`, `defs`, `ellipse`, `g`, `linearGradient`, `path`, `radialGradient`, `stop`, `svg`; path commands C, L, M, Q, Z (absolute only); solid fills, linear and radial gradients in bounding-box units with stop opacity; `opacity`, `fill-opacity`, `stroke-opacity`; strokes with width, round caps and joins; `clip-path` on a group; `transform="translate(x,y)"` only. Gradient ids are prefixed with the asset name, so files can be combined safely.

To add a species later: draw it facing right in the same style, group it into `tail`, `fin-top`, `fin-bottom`, `body`, `fin-side`, `eye`, `mouth` (or `bell`, `frill`, `tentacles` for a jelly), give the tail and side-fin pivots, add it to the manifest, and regenerate. No other code changes.
