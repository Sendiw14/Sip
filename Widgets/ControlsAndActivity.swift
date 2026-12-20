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
            ControlWidgetButton(action: OpenPourIntent()) { Label("Pour", systemImage: "iphone.gen3.radiowaves.left.and.right") }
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
            LockScreenActivity(state: context.state)
                .padding(16)
                .activityBackgroundTint(SipColor.surface.opacity(0.9))
                .widgetURL(DeepLink.today.url)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(s.percent)%", systemImage: "drop.fill").font(.headline).foregroundStyle(SipColor.accentWater)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let m = s.minutesToRun, s.phase == .preRun { Text("Run in \(m) min").font(.caption) }
                    else if let next = s.nextSip { Text("Next \(next)").font(.caption) }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(s.phase == .preRun ? "Top up \(Units.amount(s.runRemainingML, s.unit))"
                         : "\(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit))")
                        .font(.callout.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Button(intent: QuickAddIntent(.water, 250)) { Label("250 ml", systemImage: "plus") }
                            .buttonStyle(.borderedProminent).tint(SipColor.action)
                        Button(intent: SnoozeNudgeIntent()) { Text("Snooze 15 min") }.buttonStyle(.bordered)
                    }
                }
            } compactLeading: {
                Image(systemName: "drop.fill").foregroundStyle(SipColor.accentWater)
            } compactTrailing: {
                Text("\(s.percent)%").font(.caption.weight(.semibold))
            } minimal: {
                Text("\(s.percent)").font(.caption2.weight(.bold)).foregroundStyle(SipColor.accentWater)
            }
            .widgetURL(DeepLink.today.url)
        }
    }
}

struct LockScreenActivity: View {
    let state: SipActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Sip · \(Units.amount(state.countedML, state.unit)) of \(Units.amount(state.goalML, state.unit))")
                    .font(.headline)
                Spacer()
                if let next = state.nextSip { Text("Next sip \(next)").font(.caption).foregroundStyle(SipColor.textSecondary) }
            }
            if state.phase == .preRun {
                Text("Drink before your run").font(.subheadline.weight(.semibold))
                if let m = state.minutesToRun {
                    Text("\(Units.amount(state.runRemainingML, state.unit)) in the next \(m) min").font(.caption)
                }
                ProgressView(value: Double(min(state.runDrunkML, state.runTargetML)), total: Double(state.runTargetML)) {
                    Text("\(state.runDrunkML) / \(state.runTargetML) ml").font(.caption)
                }
                .tint(SipColor.accentWater)
            } else {
                ProgressView(value: Double(min(state.countedML, state.goalML)), total: Double(max(state.goalML, 1))).tint(SipColor.accentWater)
            }
            Button(intent: QuickAddIntent(.water, 250)) { Label("250 ml", systemImage: "plus") }
                .buttonStyle(.borderedProminent).tint(SipColor.action)
        }
    }
}
