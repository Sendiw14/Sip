# Sip 2.0 design pack

Exported from the Figma file "Sip 2.0 - Art direction" (file key `wqOppa7WLt2o0VVqxAjP35`) on 2026-12-21.
It goes with `docs/SIP_UPGRADE_PROMPT_02.md`. Unzip it so this folder is `design/sip2/` in the repo.

## What is here

- `screens.json`: the 69 screens (id, Figma node, name, section, tier, the old screen numbers each replaces, image, behaviour note), the 13 surface mocks, and the 7 old screens that have no new design.
- `tokens.json`: colours, gradients per lighting state, glass recipes, type styles, radii, sizes, and the Today layout numbers with test vectors.
- `screens/`: one PNG per screen, 402 by 874 points at 1x.
- `surfaces/`: the widgets, Lock Screen, Live Activity, Dynamic Island, notification, Control Center, Apple Watch and StandBy mocks.
- `layers/`: text layer trees of the key screens with exact boxes, fills, strokes and type styles.
- `art/`: species and scenery as SVG, `manifest.json`, per-layer species files, 3x reference renders, a contact sheet.
- `overview/`: one JPG per section.

## Rules for using it

1. The renders are 1x. Take numbers from `tokens.json` and `layers/`, not from the pixels.
2. Names, dates, amounts, fish positions and prices in the renders are sample data.
3. Status bar, Dynamic Island, home indicator and the drawn tab bar are mock chrome. The app uses the system ones.
4. Glass is drawn as a tinted fill with a blur. The app uses the system glass material.
5. The art is original, drawn for Sip. Do not redraw or restyle it. Four species have art (Blue Tang, Clown Fish, Golden Koi, Moon Jelly); the Sea Turtle has a silhouette only.
6. Motion, haptics and sound are described in words only. Nothing here has been prototyped.

## Known gaps in the design

- No dark versions of the plain screens.
- No dawn or dusk sky.
- Today is not drawn between about 82 percent and the goal.
- No large-text or small-phone layouts.
- Eleven of fifteen species have no art.
- The too-much-water sheet is drawn over a Today that reads 1,450 ml; in the app it appears over the real total.
- Drink factors, goal constants and the too-much-water limit are sample values that need a dietitian or doctor.
