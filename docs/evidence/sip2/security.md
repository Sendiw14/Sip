# TU7.05 Security and privacy of the upgrade

A read-only review of `git diff 3cecb69..HEAD` (pre-upgrade baseline to U7), 2026-12-21.

## Checks

1. **Nothing new leaves the device: pass.**
   - No `URLSession`, `URLRequest` or ubiquity calls in App, Shared, Watch or Widgets, before or after.
   - CloudKit use is unchanged (the Duo path from before).
   - No new packages or entitlements.
   - No new logging of drink data in app code.
   - Share sheets open only on a tap.
2. **The pour preview writes nothing: pass.**
   - The only ledger writes on Today are the quick-add `log` helper and `endPour`'s `.log` case.
   - `endPour` runs only from the press's `ended` callback.
   - Begin, move, the tick loop and cancel never write.
   - Under 30 ml (`Pour.minimumML`), or sliding out, ends as `.cancelled` or `.cancelSilently`, with no write.
3. **Sound and motion use no new permissions: pass.**
   - The `NS*UsageDescription` keys are identical to the baseline.
   - The only Info.plist change removes the launch-screen image key.
   - CoreMotion use is the existing tilt.
   - The goal flood adds a `CHHapticEngine` with haptic events only.
   - No audio session or sound API was added, so nothing can interrupt other audio.

## Findings

- **Fixed:** `-SipClock` pinned the clock even without a fixture, so a run on the real store could stamp real drinks with a wrong time. It now applies only with a fixture, like `-SipPlus` and `-SipOffline`. The finding predates the upgrade.
- **Open, owner:** the Privacy policy links in Settings and on the paywall point to `https://example.com/sip/privacy`, a placeholder. They need the real URL before release.
- **Open, low:** `-SipFixture` and `-SipGallery` are read in Release builds too. With a fixture the store is in memory, so no real data is touched. `-SipGallery` alone shows design pages over the real store, and those pages do not write. They are kept for evidence runs; they could be wrapped in `#if DEBUG` before release.
- **Not checked in depth:** that device motion stops when the tilt screen closes; the Core Haptics engine lifecycle; the Watch ledger path.
