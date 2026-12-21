import ActivityKit
import AppIntents
import SipCore
import SwiftUI
import WidgetKit

// MARK: - Control Center (46, 11.3). C-27: separate 250 and 500 controls instead of a long-press variant.

struct AddGlassControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.addGlass") {
            ControlWidgetButton(action: QuickAddIntent(.water, 250)) { Label("Add a glass", systemImage: "drop.fill") }
        }
        .displayName("Add a glass")
        .description("Adds 250 ml of water.")
    }
}

struct AddBottleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.addBottle") {
            ControlWidgetButton(action: QuickAddIntent(.water, 500)) { Label("Add a bottle", systemImage: "waterbottle.fill") }
        }
        .displayName("Add a bottle")
        .description("Adds 500 ml of water.")
    }
}

struct PausedValueProvider: ControlValueProvider {
    var previewValue: Bool { false }
    func currentValue() async throws -> Bool {
        await MainActor.run { LedgerService.isPaused(in: SharedStore.shared.mainContext) }
    }
}

struct PauseRemindersControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.pause", provider: PausedValueProvider()) { paused in
            ControlWidgetToggle("Pause reminders", isOn: paused, action: SetNudgesPausedIntent()) { on in
                Label(on ? "Paused today" : "Reminders on", systemImage: on ? "bell.slash.fill" : "bell.fill")
            }
        }
        .displayName("Pause reminders")
        .description("Stops nudges until tomorrow.")
    }
}

struct PourControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.pour") {
            ControlWidgetButton(action: OpenPourIntent()) {
                Label { Text("Pour"); Text("Tilt to log") } icon: { Image(systemName: "iphone") }
            }
        }
        .displayName("Pour")
    }
}

struct ScanControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.scan") {
            ControlWidgetButton(action: OpenScanIntent()) { Label("Scan a bottle", systemImage: "camera.viewfinder") }
        }
        .displayName("Scan a bottle")
    }
}

struct DrinkCameraControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.example.sip.camera") {
            ControlWidgetButton(action: OpenDrinkCameraIntent()) { Label("Point at a drink", systemImage: "camera.fill") }
        }
        .displayName("Point at a drink")
    }
}

// MARK: - Live Activity and Dynamic Island (44, 45)

struct SipLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SipActivityAttributes.self) { context in
            LiveActivitySurface(state: context.state)
                .activityBackgroundTint(Color(hex: 0x0B1220))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(DeepLink.today.url)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(Units.amount(s.countedML, s.unit), systemImage: "drop.fill").font(.headline)
                        .foregroundStyle(.white).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(s.percent)%").font(.headline).foregroundStyle(SipColor.accentWater).padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        if let m = s.minutesToRun, s.phase == .preRun {
                            Text("Top up \(Units.amount(s.runRemainingML, s.unit)) · run in \(m) min").font(.caption).foregroundStyle(.white)
                        }
                        ProgressBar(value: Double(min(s.countedML, s.goalML)) / Double(max(s.goalML, 1)))
                        IslandButtons(unit: s.unit)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: "drop.fill").foregroundStyle(SipColor.accentWater)
            } compactTrailing: {
                Text("\(s.percent)%").font(.caption.weight(.semibold)).foregroundStyle(SipColor.accentWater)
            } minimal: {
                Text("\(s.percent)").font(.caption2.weight(.bold)).foregroundStyle(SipColor.accentWater)
            }
            .widgetURL(DeepLink.today.url)
        }
    }
}
