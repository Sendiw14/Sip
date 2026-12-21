# TU7.04 Dead code and assets

Removed, each found unused by a search over App, Shared, Widgets, Watch, WatchWidgets, Tests and UITests:

- `App/Sources/DesignSystem/VesselView.swift` (the old vessel, `VesselView` and `VesselCanvas`; 75 lines). Today draws its water with the scene engine.
- `ReefArt.drawCoral` (the old renderer's coral; corals now come from the art pack). `ReefArt.drawFish` stays: the scene uses it as the fallback for a species without art.
- `App/Sources/Reef/ReefArt.swift` from the widget target. Since U6 the widgets draw fish from their own asset catalog.
- Unused tokens `SipColor.paceFill`, `SipRadius.bigCard` and `SipRadius.paceChip`.

Kept after checking:
- All 42 sets in `Sip2Art` are named by the art manifest or the code.
- The four `AppIconPreview-*` images are used by the Themes icon picker.

App size, Release simulator build of `Sip.app`: 35,736 KB before and 35,720 KB after (16 KB smaller). Most of the bundle is the art pack and the asset catalog, which did not change.
