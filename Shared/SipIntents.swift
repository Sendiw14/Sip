import ActivityKit
import AppIntents
import Foundation
import SipCore
import SwiftData
import WidgetKit

extension Notification.Name {
    /// Posted after any write outside `AppModel`, so the app reloads its derived state.
    static let sipLedgerChanged = Notification.Name("sipLedgerChanged")
}

extension SharedStore {
    /// The on-disk store shared by every surface in this process.
    @MainActor static let shared: ModelContainer = {
        do { return try makeContainer(inMemory: false) } catch {
            log.error("Shared store failed: \(error.localizedDescription, privacy: .public)")
            // swiftlint:disable:next force_try
            return try! makeContainer(inMemory: true)
        }
    }()

    /// Reloads widgets, the Live Activity and the app after a write from any surface.
    /// Awaited, so an intent run in the background finishes the Live Activity update before iOS suspends the app.
    @MainActor static func didWrite() async {
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
        NotificationCenter.default.post(name: .sipLedgerChanged, object: nil)
        await SipActivityController.update(LedgerService.snapshot(in: shared.mainContext))
        await syncHealth?()
    }
}

/// Drink kinds as Siri and Shortcuts see them.
enum DrinkChoice: String, AppEnum {
    case water, sparkling, coconutWater, tea, coffee, milk, juice, softDrink

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Drink"
    static let caseDisplayRepresentations: [DrinkChoice: DisplayRepresentation] = [
        .water: "Water", .sparkling: "Sparkling water", .coconutWater: "Coconut water", .tea: "Tea",
        .coffee: "Coffee", .milk: "Milk", .juice: "Juice", .softDrink: "Soft drink",
    ]

    var kind: DrinkKind { DrinkKind(rawValue: rawValue) ?? .water }
}

@MainActor
private func logAndDescribe(_ kind: DrinkKind, _ ml: Int, source: EntrySource) async -> String {
    let context = SharedStore.shared.mainContext
    let entry = LedgerService.log(kind, volumeML: ml, source: source, in: context)
    await SharedStore.didWrite()
    let snapshot = LedgerService.snapshot(in: context)
    let total = Units.amount(snapshot.countedML, snapshot.unit)
    let goal = Units.amount(snapshot.goalML, snapshot.unit)
    guard let entry else { return "Already added. You're at \(total) of \(goal)." }
    let counted = entry.countedML == entry.volumeML ? "" : ", counts as \(Units.amount(entry.countedML, snapshot.unit))"
    return "Added \(Units.amount(entry.volumeML, snapshot.unit)) of \(kind.displayName.lowercased())\(counted). You're at \(total) of \(goal)."
}

struct LogGlassIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a glass"
    static let description = IntentDescription("Adds a 250 ml glass of water to today.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = await logAndDescribe(.water, SipConfig.defaultGlassML.value, source: .siri)
        return .result(dialog: "\(reply)")
    }
}

struct LogBottleIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a bottle"
    static let description = IntentDescription("Adds a 500 ml bottle of water to today.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = await logAndDescribe(.water, 500, source: .siri)
        return .result(dialog: "\(reply)")
    }
}

struct LogCoffeeIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a coffee"
    static let description = IntentDescription("Adds a 180 ml coffee, counted at its hydration percent.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = await logAndDescribe(.coffee, 180, source: .siri)
        return .result(dialog: "\(reply)")
    }
}

struct LogDrinkIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a drink"
    static let description = IntentDescription("Adds any drink and amount to today.")

    @Parameter(title: "Drink", default: .water) var drink: DrinkChoice
    @Parameter(title: "Amount (ml)", default: 250, inclusiveRange: (50, 2_000)) var volume: Int

    static var parameterSummary: some ParameterSummary { Summary("Log \(\.$volume) ml of \(\.$drink)") }

    init() {}
    init(drink: DrinkChoice, volume: Int) {
        self.drink = drink
        self.volume = volume
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = await logAndDescribe(drink.kind, volume, source: .siri)
        return .result(dialog: "\(reply)")
    }
}

/// Widget and Live Activity buttons. Same write path, recorded as a widget log.
struct QuickAddIntent: AppIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Quick add"
    static let isDiscoverable = false

    @Parameter(title: "Drink", default: .water) var drink: DrinkChoice
    @Parameter(title: "Amount (ml)", default: 250) var volume: Int

    init() {}
    init(_ drink: DrinkChoice = .water, _ volume: Int) {
        self.drink = drink
        self.volume = volume
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        LedgerService.log(drink.kind, volumeML: volume, source: .widget, in: SharedStore.shared.mainContext)
        await SharedStore.didWrite()
        return .result()
    }
}

/// Runs in the app, like `QuickAddIntent`, so the reminders and the Watch follow at once.
struct UndoLastLogIntent: AppIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Undo last drink"
    static let description = IntentDescription("Removes the most recent drink logged today.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let undone = LedgerService.undoLast(in: SharedStore.shared.mainContext)
        await SharedStore.didWrite()
        guard let undone else { return .result(dialog: "Nothing to undo today.") }
        let unit = LedgerService.profile(in: SharedStore.shared.mainContext).volumeUnit
        return .result(dialog: "Removed \(Units.amount(undone.volumeML, unit)) of \(undone.kind.displayName.lowercased()).")
    }
}

struct TodayTotalIntent: AppIntent {
    static let title: LocalizedStringResource = "How much water have I had"
    static let description = IntentDescription("Reads today's total and what is left.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Int> {
        let s = LedgerService.snapshot(in: SharedStore.shared.mainContext)
        let left = s.leftML > 0 ? " \(Units.amount(s.leftML, s.unit)) left." : " Goal reached."
        return .result(value: s.countedML,
                       dialog: "You've had \(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit)).\(left)")
    }
}

struct PauseNudgesIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause nudges"
    static let description = IntentDescription("Stops Sip nudges until tomorrow morning.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        LedgerService.setPaused(true, in: SharedStore.shared.mainContext)
        await SharedStore.didWrite()
        return .result(dialog: "Nudges paused until tomorrow.")
    }
}

/// Control Center toggle bound to the pause state (11.3). A LiveActivityIntent runs in the app, which takes back the
/// notifications already scheduled; the widget process cannot.
struct SetNudgesPausedIntent: SetValueIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause reminders"
    @Parameter(title: "Paused") var value: Bool

    @MainActor
    func perform() async throws -> some IntentResult {
        LedgerService.setPaused(value, in: SharedStore.shared.mainContext)
        await SharedStore.didWrite()
        return .result()
    }
}

struct OpenPourIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Pour"
    static let description = IntentDescription("Opens Tilt to pour.")
    func perform() async throws -> some IntentResult & OpensIntent { .result(opensIntent: OpenURLIntent(DeepLink.pour.url)) }
}

struct OpenScanIntent: AppIntent {
    static let title: LocalizedStringResource = "Scan a bottle"
    static let description = IntentDescription("Opens the bottle scanner.")
    func perform() async throws -> some IntentResult & OpensIntent { .result(opensIntent: OpenURLIntent(DeepLink.scan.url)) }
}

struct OpenDrinkCameraIntent: AppIntent {
    static let title: LocalizedStringResource = "Point at a drink"
    static let description = IntentDescription("Opens the camera to recognise a drink.")
    func perform() async throws -> some IntentResult & OpensIntent { .result(opensIntent: OpenURLIntent(DeepLink.camera.url)) }
}

struct StartRunModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Start run mode"
    static let description = IntentDescription("Opens Run mode in Sip. Part of Sip Plus.")
    func perform() async throws -> some IntentResult & OpensIntent { .result(opensIntent: OpenURLIntent(DeepLink.run.url)) }
}

struct SnoozeNudgeIntent: AppIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Snooze 15 min"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        SharedStore.snoozeNudge?(15)
        return .result()
    }
}

/// Screens the app opens from widgets, controls, notifications and intents.
enum DeepLink: String, CaseIterable {
    case today, log, pour, scan, camera, reef, forecast, run, paywall, insights, splash, streak, askSip

    var url: URL { URL(string: "sip://\(rawValue)")! }

    init?(url: URL) {
        guard url.scheme == "sip", let host = url.host(), let link = DeepLink(rawValue: host) else { return nil }
        self = link
    }
}
