# TU7.03 Accessibility pass

Simulator "SPLIT iPhone 17 Pro", 2026-12-21. VoiceOver itself was not run (the simulator has no VoiceOver). The walk below reads the accessibility tree in the order VoiceOver visits it, which is a proxy for the walk, not proof of it.

## Contrast probe, scene screens in every lighting

`UITests/TextBoxExportTests` now has a sweep of 7 scene screens in the 4 lightings the scene can take:

- Screens: S0202 Today, S0206 dive, S0301 log sheet, S0205 goal flood, S0501 Reef, S0101 splash, S0802 Plus welcome.
- Lightings: day, hot, twilight and night. Dawn and dusk both use twilight, so the four cover the five bands.
- Output: `contrast/` holds the screenshots, the text boxes and `probe.md` (`scripts/contrast_probe.py`).
- Coverage: 7 of the roughly 35 scene and sheet ids. Earlier milestones probed S0201 to S0210 and the Reef in their own lightings (`u1`, `u2` and `u3` contrast folders). The rest (onboarding steps 2 to 7, the Duo, stories, capture and care sheets) were not swept across lightings. The accessibility audit in verify covers them in one lighting.

Results:

- **Fixed.** On the system glass sheet, "Counts as 250 ml of water" measured 4.09 to 4.19:1. All secondary text in `Logging.swift` now uses `textOnSkySecondary` (#46505E in light; unchanged in dark), and that line measures 5.59 to 5.72:1. The other lines changed with it ("Other ways", the day line) were not in the probe.
- **Probe artefacts, not failures:**
  - Text covered by another layer is still in XCUITest's element list, so the probe measures the cover over it:
    - Today's labels behind the goal flood (S0205, 14 to 15 boxes for each lighting).
    - Today's labels behind Plus welcome (S0802, 16 for each).
    - Today's labels behind the log sheet (S0301: the quick-add buttons, and the header dimmed behind the sheet).
  - Two chips where the box includes the chip, so the probe compares the chip with the sky outside it:
    - The streak chip at twilight ("12" in ink on a white chip, 2.13 measured).
    - The Reef status chip in day and hot (white on navy, 2.11 measured).
  - A crop of each was checked by eye.
- Everything else passes: Today and dive in all four lightings, the splash, and the flood's own text.

## Largest text size (Accessibility XXXL)

Ten screens are in `axxxl/`: S0101, S0102, S0202, S0205, S0301, S0401, S0501, S0701, S0702 and S0801.

- **Fixed.** On Insights, the daily average wrapped inside the number ("2." / "L" / "3"). At accessibility sizes the change chip now goes under the average, and the number stays on one line.
- **Fixed.** On You, the three stat cards broke words letter by letter ("strea / k"). At accessibility sizes they now stack.
- **Listed, not fixed.**
  - S0102: the onboarding body text runs over a passing fish at this size. It stays readable; the fish moves.
  - S0702: the Themes icon row is cut at the edge. It is a horizontal scroll, as designed.

## VoiceOver order (accessibility tree)

- **Today (S0202):**
  - Order: title, Ask Sip, streak, date, goal line, "58%, 1,050 ml to go", pace chip, "1,450, ml", the next sip card (one button), the three quick-add buttons ("Log 250 millilitres of water"), the scene ("Hydration, 1,450 of 2,500 millilitres, 58 percent"), the tab bar.
  - Every control has a label.
- **Reef (S0501):**
  - **Fixed.** The status and turtle chips read their symbols as extra items: "Water Waves" and "Decrease Speed", which is the tortoise symbol's name. The glass layer exposed the hidden image. `GlassChip` is now one element with its text as the label.
  - Order now: status chip, Reef themes, Reefdex, next-species chip, the reef ("Reef with 6 fish and 4 coral colonies", value "6 creatures"), the tab bar.
- **Log sheet (S0301):** grabber, heading "Add a drink", the four kinds (the selected one marked), "Counts as 250 ml of water", the amount as an adjustable slider, the four sizes, "Add 250 ml of water", heading "Other ways".
- **Onboarding (S0102):** wordmark heading, title, body, the arrival line, "Get started", the privacy line.

## Not done

- A real VoiceOver walk and Switch Control on a phone.
- Increase Contrast and Bold Text sweeps on scene screens. The token test covers Increase Contrast for the token pairs.
