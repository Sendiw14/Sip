# Handoff: status (2026-12-20)

The app, the widgets, the Watch app and the Watch complications all build with zero errors (Xcode 27.2, Swift 6 strict concurrency). All 47 SipCore tests pass.

## Build and run
```
xcodegen generate
xcodebuild -scheme Sip -destination id=<iPhone sim> -derivedDataPath build/DerivedData build
xcodebuild -scheme SipWatch -destination id=<Watch sim> -derivedDataPath build/DerivedData build
xcodebuild test -scheme Sip -destination id=<iPhone sim> -derivedDataPath build/DerivedData -only-testing:SipTests
xcodebuild test -scheme Sip -destination id=<iPhone sim> -derivedDataPath build/DerivedData -only-testing:SipUITests/AccessibilityAuditTests
xcrun simctl launch <sim> com.example.sip -SipFixture figmaDay|lightDay|heatDay|safety|newUser|fresh -SipPlus YES|NO [-SipOffline YES] [-SipOpen <deeplink or moment>]
```
Personal build for your own iPhone with a free (personal) team (installed and launched on 2026-12-20). `SIP_SIGNING=personal` leaves out iCloud, push, WeatherKit and App Groups, which a free team cannot sign (xcodebuild leaves the App Group list empty in a free profile). Sip then stays on the phone, shows its no-weather states, and the widgets cannot read its numbers; the app, Health, the Live Activity and the Watch link still work. Free-team apps expire after 7 days, and a free team can have only 3 apps on a device:
```
xcodebuild -scheme Sip -destination id=<iPhone UDID> -derivedDataPath build/DeviceData -allowProvisioningUpdates DEVELOPMENT_TEAM=<team id> SIP_ID_PREFIX=<your prefix> SIP_SIGNING=personal build
xcrun devicectl device install app --device <iPhone UDID> build/DeviceData/Build/Products/Debug-iphoneos/Sip.app
```
With a paid team, drop `SIP_SIGNING=personal` to get every capability.

`-SipOpen` (DEBUG only) opens a `sip://` deep link, or a `Moment` such as `plusWelcome` or `energy`, without the system "Open in Sip?" dialog.
`-SipOffline YES` (fixtures only) shows the offline banner and the Duo offline state without cutting the network.
To shake the simulator: `xcrun simctl spawn <sim> notifyutil -p com.apple.UIKit.SimulatorShake`.

## Checked in the simulator
- Onboarding from a fresh install: 01a, 02, 03, 13 (real Allow buttons for reminders, Health and weather), 14 iCloud choice (button disabled with no iCloud account), 15, then Today. The Health sheet (73) opens from inside onboarding. There was no crash; the earlier `saveProfile` crash reports came from older builds.
- Today: morning (16), day (04 with mix 57), light day card (75), first log with toast, fish and Undo.
- Logging: log sheet (05), tilt pour, bottle scan and drink camera fallbacks, Ask Sip (27), Run mode (50).
- Insights (06), weekly recap (07), forecast (21), year (33), year in reef (62), share card (34).
- Reef (08), reef themes (32, Night reef preview).
- You (10), reminders (51), privacy and data (39), delete-all sheet (53, cancelled), privacy at a glance (72), settings (11) with alternate icons (the system confirmed switching to Midnight and back to Ocean), drinks and cups (09), edit drink (36), units (37; ounces flow through Today).
- Duo (28), Pearls (61), Challenges (30), Splash (60), Streak at risk (24), Too much water (69), Paywall with Plus.
- Dark mode on Today. The largest accessibility text size on Today: the hero card and quick-add row now stack instead of truncating.
- Watch app (48) on a watchOS 27.2 simulator: the ring updates when +500 is tapped.
- Second pass: rhythm (20), nudge limits (76), goal explainer (70), drink factors (71), shortcuts (38, the phrases match the App Shortcuts), help (40), shake-to-feedback with a screenshot, invite (29), Duo offline (78) and empty (81), the offline banner (42), the hot-day card (59), energy check-in (22, including a saved check-in), Plus welcome (54).
- Fixed during the second pass: rhythm times wrapped; energy chips broke words; Plus welcome text was unreadable over the reef; "last seen" and invite expiry used the real clock instead of the app clock; "1 check-ins" and "1 days"; shake-to-feedback was promised in Help but missing.

## Automated tests (SipTests, hosted in the app on the iPhone simulator)
- StoreTests (6): products load; yearly and monthly purchases unlock Plus; expiry and refund lock it again; Ask to Buy stays pending and locked; a failed purchase shows the error. These use StoreKitTest with `App/Products.storekit`.
- HealthTests (5): every source of a drink reaches HealthKit, the widget's button included; a repeat adds nothing; an edit replaces and an undo deletes. `HealthAccessTests` grants Health on the simulator first (`scripts/verify.sh full` runs it).
- WatchLinkTests: a drink that arrives twice from the Watch is stored once; bad payloads are rejected; the iPhone's goal, unit and day start reach the Watch; drinks logged away from the iPhone count at once.
- DuoTests (6): stop sharing, splash limit and splashes shown once, without iCloud.
- LiveActivityTests (1): the Live Activity's 250 ml button (QuickAddIntent) updates the activity, and undo restores it.

## Accessibility audits (SipUITests)
`AccessibilityAuditTests` walks onboarding, every tab, the log sheet, Duo, Challenges and Invite, and runs Xcode's accessibility audit on each screen in two passes (everything, then Dynamic Type and clipped text). The audit fixes were: contrast (hero text, Plus badge, forecast delta, Run mode label, dark-mode water colour, the prominent buttons' tint), fixed font sizes converted to scaled fonts, 44 pt hit areas, pearl grid labels, and layouts that scroll or restack at accessibility text sizes.
Earlier audit runs silently skipped the tab and moment tests: the test runner crashed on flagged elements without a frame. That is fixed, and the full dark run (2026-12-20) covers every screen. What it found:
- Fixed: the hot-day chip (ink on a see-through fill went dark-on-dark), the Plus welcome card (coral showed through behind the text), the "Stop sharing" hit area, VoiceOver reading the welcome preview's sample numbers, the streak badge exposing its flame and number separately, the Duo avatar initials being read aloud, and "Weather" breaking mid-word at large sizes.
- Checked by hand and left: contrast flags on Liquid Glass (Reef level capsule and rules card, the streak badge, sheet backgrounds such as "Counts as" and "SPLASH"), the energy buttons while disabled (exempt), the disabled iCloud button (no account in the simulator), toolbar "Close" buttons and the streak badge not growing past the navigation bar's cap.
- Backlog, not fixed: at accessibility text sizes many sheets and moments clip text, because their content does not scroll at the medium detent or in a fixed layout: log, pour, scan, camera, Ask Sip, splash, streak at risk, Plus welcome, goal (52), month (19) and year (33) labels. Several list rows (You, Settings, Privacy, Help, Rhythm, Units, Drinks) are flagged as partly not scaling and need a look at their line limits.
## Checked in the simulator (third pass)
- Watch paired with the iPhone simulator: phone logs move the Watch ring, and a Watch +500 shows on the phone once. On the simulator `transferUserInfo` was never delivered, so the link also sends a live message when the phone is reachable; the receiver drops duplicates by id.
- Live Activity: it starts from Run mode, shows in the Dynamic Island (compact) and on the Lock Screen, and the 250 ml button logs.
- Home Screen widget: it appears in the widget gallery with its preview, and once placed shows the "part of Sip Plus" state when Plus is not owned.
- Largest text size: welcome, goal, permissions, sync choice, plan summary, Insights, Reef, You and the log sheet.

## Still not covered
No full VoiceOver pass has been done; labels were read through the accessibility tree and the audits. At the largest text size, Search, the Settings subscreens, most moments and the widgets were not checked. The expanded Dynamic Island and the unlocked widget on the Home Screen were not seen (the simulator did not expand the island, and Plus cannot be bought with `simctl launch`).

## Unverified by design (needs hardware, an Apple account or a second person)
- CloudKit sync and Duo sharing between two accounts.
- Real StoreKit purchases through App Store Connect (the StoreKitTest flows above pass). Products load in the app only when it runs from Xcode with `Products.storekit`; `simctl launch` shows "Try again".
- WeatherKit and iCloud on a signed build. The simulator build is signed with automatic signing and carries the HealthKit, iCloud, WeatherKit and App Group entitlements, but the identifiers are `com.example.*` placeholders.
- Camera, Vision recognition and tilt pour on a real device.
- Background Watch-to-phone delivery through `transferUserInfo` (the simulator never delivered it), and the complications on a watch face.
- The Live Activity and the widgets on a device.

## Owner decisions still open
- Real bundle ids, team, App Group and iCloud container names.
- The privacy policy URL (a placeholder in 72).
- The safety threshold (69) is a sample and needs a clinician's review.
