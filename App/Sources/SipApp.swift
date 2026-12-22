import CloudKit
import AppIntents
import SipCore
import SwiftUI
import UIKit
import UserNotifications

@main
struct SipApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some Scene {
        WindowGroup { root }
    }

    private var root: some View {
            RootView()
                .environment(delegate.model)
                .environment(world)
                .onOpenURL { url in
                    if let link = DeepLink(url: url) { delegate.model.open(link) }
                }
                #if DEBUG
                // `-SipOpen <deep link or Moment>` opens a screen at launch for simulator checks, without the system dialog.
                .task {
                    try? await Task.sleep(for: .milliseconds(600))
                    guard let raw = UserDefaults.standard.string(forKey: "SipOpen") else { return }
                    if let link = DeepLink(rawValue: raw) { delegate.model.open(link) } else { delegate.model.moment = Moment(rawValue: raw) }
                }
                #endif
    }
}

/// iOS hands an opened Duo invite to the scene, not to SwiftUI.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    static var onInvite: (@MainActor (CKShare.Metadata) async -> Void)?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        if let invite = options.cloudKitShareMetadata { Task { await Self.onInvite?(invite) } }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith invite: CKShare.Metadata) {
        Task { await Self.onInvite?(invite) }
    }
}

/// Owns the model so notification actions can log while the app is in the background.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let model: AppModel = LaunchOptions.makeModel()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        model.nudges.registerCategories()
        model.store.start()
        SceneDelegate.onInvite = { [model] in await model.acceptInvite($0) }
        SharedStore.linkContext = model.context
        SharedStore.syncHealth = { [model] in await model.syncHealth() }
        WatchLink.shared.onReceive = { [model] in model.ledgerChangedOutside() }
        WatchLink.shared.onWatchList = { [model] in model.watchListed($0) }
        // A drink from a widget or Siri can come before the link is ready, so today's numbers go out again when it is.
        WatchLink.shared.onActivate = { [model] in model.sendToday() }
        SharedStore.snoozeNudge = { [model] in model.nudges.snooze(minutes: $0) }
        WatchLink.shared.activate()
        SipShortcuts.updateAppShortcutParameters()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let link = response.notification.request.content.userInfo["link"] as? String
        await MainActor.run {
            switch action {
            case NudgeScheduler.add250: model.log(.water, volumeML: 250, source: .notification)
            case NudgeScheduler.add500: model.log(.water, volumeML: 500, source: .notification)
            case NudgeScheduler.snooze: model.nudges.snooze()
            default:
                if link == "recap" { model.moment = .recap }
                else if let link, let deep = DeepLink(rawValue: link) { model.open(deep) }
                else { model.selectedTab = .today }
            }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

extension AppModel {
    /// Routes a `sip://` link from a widget, control, notification or intent.
    func open(_ link: DeepLink) {
        switch link {
        case .today: selectedTab = .today; moment = nil
        case .insights: selectedTab = .insights; moment = nil
        case .reef: selectedTab = .reef; moment = nil
        case .log: selectedTab = .today; moment = .log
        case .pour: moment = .pour
        case .scan: moment = .scan
        case .camera: moment = .camera
        case .askSip: moment = .askSip
        case .forecast: moment = hasPlus ? .forecast : .paywall
        case .run: moment = hasPlus ? .run : .paywall
        case .paywall: moment = .paywall
        case .splash: moment = .splash
        case .streak: moment = .streakRisk
        }
    }
}

/// Siri, Spotlight and the Action button (11.5). Every phrase includes the app name (C-16).
struct SipShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogGlassIntent(), phrases: ["Log a glass in \(.applicationName)", "Add a glass in \(.applicationName)"],
                    shortTitle: "Log a glass", systemImageName: "drop.fill")
        AppShortcut(intent: LogCoffeeIntent(), phrases: ["Log a coffee in \(.applicationName)"],
                    shortTitle: "Log a coffee", systemImageName: "mug.fill")
        AppShortcut(intent: TodayTotalIntent(), phrases: ["How much water have I had in \(.applicationName)", "\(.applicationName) total"],
                    shortTitle: "Today's total", systemImageName: "chart.bar.fill")
        AppShortcut(intent: PauseNudgesIntent(), phrases: ["Pause nudges in \(.applicationName)", "Pause \(.applicationName) nudges"],
                    shortTitle: "Pause nudges", systemImageName: "bell.slash.fill")
        AppShortcut(intent: StartRunModeIntent(), phrases: ["Start run mode in \(.applicationName)"],
                    shortTitle: "Run mode", systemImageName: "figure.run")
        AppShortcut(intent: OpenPourIntent(), phrases: ["Open Pour in \(.applicationName)"],
                    shortTitle: "Pour", systemImageName: "iphone.gen3.radiowaves.left.and.right")
        AppShortcut(intent: OpenScanIntent(), phrases: ["Scan a bottle in \(.applicationName)"],
                    shortTitle: "Scan a bottle", systemImageName: "camera.viewfinder")
        AppShortcut(intent: UndoLastLogIntent(), phrases: ["Undo last drink in \(.applicationName)"],
                    shortTitle: "Undo last", systemImageName: "arrow.uturn.backward")
    }
}

/// Launch arguments of a test build (7.7, 16.5); a shipping build ignores them all:
/// `-SipFixture figmaDay|fresh|heatDay|lightDay|safety|newUser` uses an in-memory store,
/// `-SipClock 2026-12-13T16:10:00` pins the clock (local time) and lets it run from there, for fixtures only,
/// `-SipPlus YES|NO` overrides the Plus entitlement for fixtures only,
/// `-SipOffline YES` shows the offline states for fixtures only.
enum LaunchOptions {
    /// Where every `-Sip...` argument is read; nil in a shipping build, so none can open a fixture or set Plus.
    /// SIP_LAUNCH_ARGUMENTS is only for the Release draw-time run in docs/evidence/sip2/perf.md.
    static var arguments: UserDefaults? {
        #if DEBUG || SIP_LAUNCH_ARGUMENTS
        .standard
        #else
        nil
        #endif
    }

    @MainActor
    static func makeModel() -> AppModel {
        let defaults = arguments
        // A Sip 2.0 screen id (`-SipFixture S0202`) names a Gallery entry, which names the data fixture (11.2).
        let named = defaults?.string(forKey: "SipFixture")
        let entry = Gallery.launch
        let fixture = entry?.fixture ?? named
        var clock: () -> Date = { Date() }
        let pinnedDefault: String? = switch fixture {
        case "figmaDay", "heatDay", "safety": "2026-12-13T16:10:00"
        case "lightDay": "2026-12-14T07:40:00"
        default: nil
        }
        // Fixtures only, like -SipPlus: a pinned clock on the real store would stamp real drinks with the wrong time.
        if fixture != nil, let iso = defaults?.string(forKey: "SipClock") ?? entry?.clock ?? pinnedDefault, let pinned = localDate(iso) {
            let launched = Date()
            clock = { pinned.addingTimeInterval(Date().timeIntervalSince(launched)) }
        }
        let plus: Bool? = fixture == nil ? nil : defaults?.object(forKey: "SipPlus").map { _ in defaults?.bool(forKey: "SipPlus") == true } ?? entry?.plus
        let weather: WeatherSnapshot? = switch fixture {
        case nil, "fresh": nil
        case "heatDay": .curve(max: 33, humid: true)
        default: .curve(max: 31, humid: true)
        }
        let start = clock()
        let todayKey = DayBucketing.dayKey(for: start, timeZone: .current, dayStartMinutes: 240)
        var partners: [Partner]? = switch fixture {
        case nil: nil
        case "fresh", "newUser": []
        default: [InMemorySharing.maya(todayKey: todayKey, now: start)]
        }
        if entry?.solo == true { partners = [] }
        let model = AppModel(inMemory: fixture != nil, clock: clock, weatherFixture: weather, plusOverride: plus, partners: partners)
        if let fixture, fixture != "fresh" { Fixtures.seed(fixture, into: model) }
        if fixture != nil { model.forceOffline = defaults?.bool(forKey: "SipOffline") == true || entry?.offline == true }
        if let entry { Gallery.apply(entry, to: model) }
        return model
    }

    private static func localDate(_ iso: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f.date(from: iso)
    }
}
