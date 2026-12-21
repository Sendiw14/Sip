# U5 copy audit (TU5.06)

Scope: every user-visible string added or changed in U5 (`git diff 6804b14 -- App/Sources`), checked against the voice rules (master prompt 4.4), health safety (15.4) and honesty.

## Findings

| # | Where | Rule | Finding | Fix |
|---|---|---|---|---|
| 1 | Insights week: daily average, delta chip, per-day VoiceOver values | 4.4 units: weekly figures in litres, following the unit setting | The figures were drawn as litres with a fixed "L", so ounces and cups were ignored. | Fixed: they use `fmtLong`, the same formatter as the rest of the app ("2.3 L", "81 oz", "10.1 cups"). |

## Checked, no change

- Never guilt: no new copy names a miss. Dip card: "7 PM to 10 PM is your dip. A glass then evens out your day."
- Numbers first: Insights, Day, Month, Forecast and You lead with the figure.
- No medical claims: goal screens keep "General guidance, not medical advice."; the forecast keeps its guidance line.
- Sentence case: every new label and section title ("Daily average", "Smart sources", "Say to Siri", "What shaped it").
- Verb-first buttons: "Add a drink", "Try free", "Invite a friend", "Send a splash".
- Honesty: the reef banner counts come from the ledger by the reef engine's own rules (D-58). Privacy lines are unchanged from U4 and match the code: "Your duo sees your daily percent and streak only."
- Units in millilitres for today: Day ("1,450 ml of 2,500 ml") follows the unit setting through `Units.suffix` and `fmt`.

Strings came from the diff, so text built at run time from the engines was read in the code rather than as literals.
