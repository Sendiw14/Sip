<div align="center">

<img src="App/Resources/Assets.xcassets/AppIconPreview-Ocean.imageset/preview.png" alt="Sip app icon" width="112" />

# Sip

### Every glass grows a reef.

**A calmer way to drink enough water, and something alive to show for it.**

Native water tracking for **iPhone + Apple Watch**. Built with SwiftUI, connected to Apple Health, and designed around one simple gesture: touch the water.

<br />

<p>
  <img src="https://img.shields.io/badge/iOS-26%2B-0B57D0?style=for-the-badge&logo=apple&logoColor=white" alt="iOS 26 or later" />
  <img src="https://img.shields.io/badge/watchOS-26%2B-4FC3F7?style=for-the-badge&logo=apple&logoColor=0B1220" alt="watchOS 26 or later" />
  <img src="https://img.shields.io/badge/Swift-6-FF7A59?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-A08CEB?style=for-the-badge" alt="MIT license" /></a>
</p>

<p>
  <a href="#the-experience">Experience</a> &nbsp;·&nbsp;
  <a href="#screenshots">Screenshots</a> &nbsp;·&nbsp;
  <a href="#features">Features</a> &nbsp;·&nbsp;
  <a href="#technology">Technology</a> &nbsp;·&nbsp;
  <a href="#get-started">Get started</a> &nbsp;·&nbsp;
  <a href="#project-status">Status</a>
</p>

<sub>Designed & maintained by <a href="https://github.com/Sendiw14"><strong>Sendiw</strong></a></sub>

</div>

---

## The experience

Your day is a body of water, and you fill it.

Sip turns the Today screen into a living scene. The water rises as you drink, fish swim through it, and each goal day helps a reef grow underneath. It learns when you tend to fall behind and nudges you then, not all day long.

Built around three simple moments:

| 💧 **Pour** | 📈 **Understand** | 🪸 **Grow** |
|:--|:--|:--|
| Tap or hold the water to log a drink. Release when the amount looks right. | See your week, your dips, and how heat, coffee and runs shape your need. | Fill your day to bring new fish and corals to your reef. |

> **Privacy is part of the product, not an afterthought.** No account is needed, and Sip has no server or analytics of its own. In Apple Health it reads your weight and water and writes the water you log. Friends you invite see your name, percent and streak, never your drinks.

## Screenshots

<div align="center">
  <p><sub>Captured on an iPhone simulator using seeded example data.</sub></p>

  <table>
    <tr>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0102.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0102.png" alt="Sip welcome screen with fish swimming under the waterline" width="260" />
        </a>
      </td>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0202.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0202.png" alt="Sip Today screen at 1,450 of 2,500 ml" width="260" />
        </a>
      </td>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0203.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0203.png" alt="Pouring 180 ml by holding the water" width="260" />
        </a>
      </td>
    </tr>
    <tr>
      <td align="center"><strong>01 — Dive in</strong><br /><sub>Welcome & onboarding</sub></td>
      <td align="center"><strong>02 — See your day</strong><br /><sub>Today & pace</sub></td>
      <td align="center"><strong>03 — Hold to pour</strong><br /><sub>Logging a drink</sub></td>
    </tr>
    <tr>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0401.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0401.png" alt="Sip Insights week view with daily columns" width="260" />
        </a>
      </td>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0501.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0501.png" alt="Sip reef at lagoon level 4 with corals and fish" width="260" />
        </a>
      </td>
      <td width="33%" align="center">
        <a href="docs/evidence/sip2/fidelity/captures/S0601.png">
          <img src="docs/evidence/sip2/fidelity/captures/S0601.png" alt="Duo screen comparing two friends' water levels" width="260" />
        </a>
      </td>
    </tr>
    <tr>
      <td align="center"><strong>04 — Find your rhythm</strong><br /><sub>Insights & trends</sub></td>
      <td align="center"><strong>05 — Watch it grow</strong><br /><sub>Your reef</sub></td>
      <td align="center"><strong>06 — Drink together</strong><br /><sub>Duo</sub></td>
    </tr>
  </table>
</div>

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>💧 Logging</h3>
      Tap, hold to pour, tilt to pour, scan a bottle, point the camera at a drink, or type it to Ask Sip.
    </td>
    <td width="50%" valign="top">
      <h3>◎ A goal that fits</h3>
      Set from your body and activity and raised on hot days, with a clear explanation and a too-much-water warning.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h3>✦ Insights</h3>
      Week, day and month views, an hourly thirst forecast, a weekly recap, and your year.
    </td>
    <td valign="top">
      <h3>🪸 Reef</h3>
      Fish and corals arrive as you reach goals. Collect them in the Reefdex and change the reef's theme.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h3>♡ Duo</h3>
      Share your progress through iCloud, send a splash, collect pearls, and take on challenges together.
    </td>
    <td valign="top">
      <h3>⌚ Apple Watch</h3>
      Log from the wrist and keep the same goal, units and drinks as your iPhone, with complications.
    </td>
  </tr>
</table>

**Beyond the main screens:** Home Screen, Lock Screen and StandBy widgets, a Control Center control, Siri and Shortcuts, Run mode with a Live Activity, smart reminders, data export, and Sip Plus built with StoreKit.

<details>
<summary><strong>More about how Sip handles your data</strong></summary>

- **Apple Health.** Sip reads body weight and water, and writes water. Heart rate is never read. You can turn writing off.
- **On-device understanding.** Ask Sip and drink recognition run on the iPhone. Photos are never saved or sent.
- **Weather.** Approximate location is used with Apple's WeatherKit to adjust the goal on hot days. It is optional.
- **iCloud.** Your own drinks can sync through your private iCloud. Duo uses Apple's CloudKit, and friends see your name, percent and streak only.
- **No tracking.** The app's privacy manifest declares no tracking and no collected data types.

</details>

## Design philosophy

Sip is designed to feel like **looking into clear water**.

- **One living scene:** the sky and water follow the time of day, from dawn to night.
- **The number comes first:** large, readable amounts sit on the waterline.
- **Purposeful motion:** ripples, pours and a goal flood, each with a Reduce Motion and Low Power version.
- **Accessibility in mind:** Dynamic Type, VoiceOver labels, measured contrast, and a button for every gesture.

The interface is native SwiftUI, not a web view. Read the [design decisions](docs/DECISIONS.md) for the details.

## Technology

| Layer | Technologies |
|---|---|
| Platform | **iOS 26+**, **watchOS 26+** |
| Language & UI | **Swift 6** with strict concurrency, **SwiftUI**, **Swift Charts** |
| Health & weather | **HealthKit**, **WeatherKit** |
| Local state & persistence | **SwiftData**, App Groups |
| Sharing | **CloudKit** |
| Capture & language | **Vision**, **AVFoundation**, **Core Motion**, **Foundation Models** |
| Apple Watch | **WatchConnectivity**, watchOS app, complications |
| System features | **WidgetKit**, **App Intents**, **ActivityKit**, Core Haptics |
| Purchases | **StoreKit** |
| Project configuration | **XcodeGen** via `project.yml` |
| Validation | **Swift Testing**, **XCTest**, **XCUITest**, StoreKit tests, accessibility audits |

**No third-party package dependencies.** Sip is built with Apple frameworks and the code in this repository.

## Architecture

The Xcode project is generated from `project.yml`. Goal, forecast, streak, reef and safety logic lives in `Packages/SipCore`, without UI, so it can be tested on its own.

```mermaid
flowchart TD
    A["iPhone · Watch · Widgets · Siri"] -->|"Log a drink"| B["Ledger · SwiftData"]
    B --> C["SipCore engines<br/>Goal · Forecast · Streak · Reef · Safety"]
    H["Apple Health · Weather"] --> C
    C --> D["App state"]
    D --> E["Sip iPhone · SwiftUI"]
    D --> F["Widgets · Live Activity"]
    D --> G["Paired Apple Watch"]
    D --> I["Duo · CloudKit"]
    B -->|"Water"| J["Apple Health"]
```

<details>
<summary><strong>Explore the repository structure</strong></summary>

```text
Sip/
├── App/                      iPhone app, assets, privacy manifest
├── Watch/                    watchOS app
├── WatchWidgets/             Watch complications
├── Widgets/                  Widgets, control and Live Activity
├── Shared/                   Records and store used by every target
├── Packages/
│   └── SipCore/              Goal, forecast, streak, reef, safety logic
├── Tests/                    App unit tests
├── UITests/                  UI tests and accessibility audits
├── design/                   Design pack and artwork
├── docs/                     Decisions, status and test evidence
├── scripts/                  Verification and asset tooling
├── project.yml               XcodeGen source of truth
├── Sip.xcodeproj/            Committed Xcode project
└── LICENSE                   MIT license
```

</details>

## Get started

### Requirements

- macOS and **Xcode 27** (the development toolchain used for the project)
- An iPhone simulator with **iOS 26+**
- For Watch features, **watchOS 26+** and a paired simulator or device
- **XcodeGen** to regenerate the project or run the verification script
- An Apple development team for signing to physical devices

### 1. Clone

```bash
git clone https://github.com/Sendiw14/Sip.git
cd Sip
```

### 2. Open the project

```bash
open Sip.xcodeproj
```

Select the **Sip** scheme and your iPhone simulator, then build and run from Xcode.

### 3. Regenerate the project (optional)

If you modify `project.yml` or target configuration:

```bash
brew install xcodegen
xcodegen generate
```

**Running on a physical device?** The bundle identifiers are `com.example.*` placeholders. Follow the personal build steps in [HANDOFF.md](docs/HANDOFF.md).

### Tests

Boot an iPhone simulator, then:

```bash
scripts/verify.sh quick   # core and app unit tests
scripts/verify.sh full    # adds the Watch build, UI tests, accessibility audit and design checks
```

## Project status

**Open-source project · Active development / pre-release.**

The planned features are built and checked on simulators. Sip is **not yet ready for App Store submission**. Outstanding items include testing on a real iPhone and Watch, Duo between two iCloud accounts, registered identifiers, prices, a live privacy policy page, a professional review of the goal and safety limits, and final art for some reef species.

<sub>Goals and forecasts are general guidance, not medical advice.</sub>

## Documentation

| Document | Why it matters |
|---|---|
| [Status](docs/STATUS.md) | What is built and how it was checked |
| [Decisions](docs/DECISIONS.md) | Design and engineering decisions |
| [Handoff](docs/HANDOFF.md) | Build, device install and test notes |
| [Owner to-do](docs/OWNER_TODO.md) | Device checks and steps before release |
| [Final gate report](docs/evidence/sip2/gate-D.md) | Measurements, known defects and limits |
| [Assets](docs/ASSETS.md) | Artwork and its sources |

## Creator & license

**Created and maintained by [Sendiw (@Sendiw14)](https://github.com/Sendiw14).**

Sip is open source under the [MIT License](LICENSE). © 2026 Sendiw14.

---

<div align="center">

<strong>Small sips. Living water.</strong>

<sub>Made with SwiftUI · Designed around the way you drink.</sub>

</div>
