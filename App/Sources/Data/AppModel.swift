import CloudKit
import Foundation
import Network
import Observation
import OSLog
import SipCore
import StoreKit
import SwiftData
import UIKit
import UserNotifications
import WidgetKit

enum AppTab: Hashable { case today, insights, reef, you }

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let entryID: UUID?
}

struct Celebration: Identifiable, Equatable {
    let id = UUID()
    let reachedAt: Date
    let countedML: Int
    let streak: Int
}

enum DayPhase { case morning, day, night, goalDone }

/// Full-screen moments and sheets opened from anywhere: deep links, notifications, intents.
enum Moment: String, Identifiable {
    case log, pour, scan, camera, askSip, forecast, run, paywall, plusWelcome, safety, streakRisk, splash, recap, energy, connectHealth, watchDiffers
    var id: String { rawValue }
}

/// Composition root and single owner of app state. Every write goes through `log`, `update` or `delete`.
@MainActor @Observable
final class AppModel {
    private let container: ModelContainer
    let context: ModelContext
    private let clock: () -> Date
    let timeZone: TimeZone
    let storageIsTemporary: Bool
    let isFixture: Bool
    let nudges = NudgeScheduler()
    let health = HealthService()
    let weather: WeatherProvider
    let store: StoreService
    let duo: any SharingProviding

    private(set) var profile: Profile
    private(set) var entries: [DrinkEntry] = []
    private(set) var now: Date
    private(set) var logCount = 0
    var toast: Toast?
    var celebration: Celebration?
    var selectedTab: AppTab = .today
    /// Search lives on the Insights root (D-16 changed).
    var searchActive = false
    var moment: Moment?
    var logDayKey: String?
    /// 77: drinks the Watch holds that this iPhone has never seen. The sheet asks about them once per launch.
    private(set) var onlyOnWatch: [DrinkEntry] = []
    private var watchList: [WatchLink.Transfer] = []
    @ObservationIgnored private var askedAboutWatch = false
    @ObservationIgnored private var settingsChange: Task<Void, Never>?
    var notificationStatus: UNAuthorizationStatus = .notDetermined
    var nudgesSentToday = 0
    /// 42: drinks always save locally; this only drives the banner.
    private var networkOffline = false
    /// Set only by the `-SipOffline` fixture flag, to show the offline states without cutting the network.
    var forceOffline = false
    var isOffline: Bool { networkOffline || forceOffline }
    @ObservationIgnored private let pathMonitor = NWPathMonitor()

    private static let log = Logger(subsystem: "com.example.sip", category: "ledger")

    init(inMemory: Bool, clock: @escaping () -> Date, timeZone: TimeZone = .autoupdatingCurrent,
         weatherFixture: WeatherSnapshot? = nil, plusOverride: Bool? = nil, partners: [Partner]? = nil) {
        self.clock = clock
        self.timeZone = timeZone
        isFixture = inMemory
        var temporary = false
        let container: ModelContainer
        if inMemory {
            container = (try? SharedStore.makeContainer(inMemory: true)) ?? SharedStore.shared
        } else {
            do { container = try SharedStore.makeContainer(inMemory: false) } catch {
                // The app still works for this session; the banner tells the person drinks will not be kept.
                Self.log.error("Store failed to open: \(error.localizedDescription, privacy: .public)")
                temporary = true
                container = (try? SharedStore.makeContainer(inMemory: true)) ?? SharedStore.shared
            }
        }
        storageIsTemporary = temporary
        self.container = container
        context = container.mainContext
        now = clock()
        weather = WeatherProvider(fixture: weatherFixture)
        store = StoreService(debugOverride: plusOverride)
        if let partners {
            duo = InMemorySharing(partners: partners)
        } else {
            duo = CloudSharing()
        }
        profile = Profile()
        profile = loadProfile()
        // The last forecast of today counts from the first moment, as it does in the widgets.
        if !inMemory { weather.restore(day: todayKey) }
        reload()
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let offline = path.status != .satisfied
            Task { @MainActor in self?.networkOffline = offline }
        }
        pathMonitor.start(queue: DispatchQueue(label: "sip.path"))
        NotificationCenter.default.addObserver(forName: .sipLedgerChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.ledgerChangedOutside() }
        }
    }

    // MARK: - Clock

    func tick() { now = clock() }

    var minuteOfDay: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let p = calendar.dateComponents([.hour, .minute], from: now)
        return (p.hour ?? 0) * 60 + (p.minute ?? 0)
    }

    var todayKey: String { DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes) }
    /// Local noon on a day key, so a drink added to a past day buckets into it.
    func localNoon(of key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    var yesterdayKey: String { DayBucketing.key(todayKey, addingDays: -1) }

    // MARK: - Formatting in the person's unit (37)

    var unit: VolumeUnit { profile.volumeUnit }
    func fmt(_ ml: Int) -> String { Units.amount(ml, unit) }
    /// "2 hours ago", measured from the app's clock so a pinned fixture clock reads right too.
    func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.dateTimeStyle = .named
        return f.localizedString(for: date, relativeTo: now)
    }
    func fmtLong(_ ml: Int) -> String { Units.long(ml, unit) }

    // MARK: - Derived state (never stored)

    var hasPlus: Bool { store.hasPlus }

    /// Hot-day extra applies only when weather is on, the forecast is in, and the person did not set the goal.
    /// Only today's forecast, by Sip's own day, as `SharedStore.cachedWeather` gives it to the widgets.
    var todayWeather: WeatherSnapshot? { weather.dayKey == nil || weather.dayKey == todayKey ? weather.snapshot : nil }

    var goal: GoalResult {
        var input = profile.goalInput
        if profile.weatherOn, profile.reminders.adaptToHeat, let w = todayWeather { input.forecastMaxC = w.maxTempC }
        return GoalEngine.goal(input, unit: unit)
    }
    var goalML: Int { goal.goalML }
    var baseGoalML: Int { GoalEngine.goal(profile.goalInput).goalML }
    var isHotDay: Bool { (todayWeather?.maxTempC ?? 0) > 32 && profile.weatherOn }

    func entries(on dayKey: String) -> [DrinkEntry] { entries.filter { $0.dayKey == dayKey } }
    func counted(on dayKey: String) -> Int { entries(on: dayKey).reduce(0) { $0 + $1.countedML } }

    var todayEntries: [DrinkEntry] { entries(on: todayKey) }
    var countedToday: Int { counted(on: todayKey) }
    var progressToday: Double { goalML > 0 ? Double(countedToday) / Double(goalML) : 0 }
    var percentToday: Int { goalML > 0 ? countedToday * 100 / goalML : 0 }
    var leftToday: Int { max(0, goalML - countedToday) }

    var firstKey: String? { entries.map(\.dayKey).min() }

    /// Contiguous days from the first log to today, before freezes. Past days use today's base goal.
    /// shortcut: no per-day goal history (DaySummaryRecord); add it when goals vary by weather.
    private var rawHistory: [DayStatus] {
        let today = todayKey
        guard let first = firstKey, first <= today else { return [DayStatus(dayKey: today, countedML: 0, goalML: goalML)] }
        var totals: [String: Int] = [:]
        for e in entries { totals[e.dayKey, default: 0] += e.countedML }
        let count = DayBucketing.days(from: first, to: today) + 1
        return (0..<count).map { i in
            let key = DayBucketing.key(first, addingDays: i)
            return DayStatus(dayKey: key, countedML: totals[key] ?? 0, goalML: key == today ? goalML : baseGoalML)
        }
    }

    var freezes: FreezeEngine.Result {
        FreezeEngine.apply(rawHistory, manual: Set(profile.frozenDayKeys), auto: profile.autoFreeze)
    }

    var history: [DayStatus] {
        let frozen = freezes.frozenKeys
        return rawHistory.map { DayStatus(dayKey: $0.dayKey, countedML: $0.countedML, goalML: $0.goalML, frozen: frozen.contains($0.dayKey)) }
    }

    var streak: Int { StreakEngine.currentStreak(history) }
    var bestStreak: Int { StreakEngine.longestRun(history) { $0.countsForStreak || $0.frozen } }
    var goalDays: Int { history.filter(\.isGoalDay).count }
    var daysOfData: Int { firstKey.map { DayBucketing.days(from: $0, to: todayKey) + 1 } ?? 0 }
    /// This calendar year: "Your year", the share card and the Insights row must agree.
    var year: YearReplay.Year {
        YearReplay.year(Int(todayKey.prefix(4)) ?? 2026, history: history, entries: entries, pearlKeys: Set(pearlKeys))
    }
    /// Since the first drink.
    var totalCountedML: Int { entries.reduce(0) { $0 + $1.countedML } }

    var reefProgress: ReefProgress {
        let h = history
        return ReefProgress(hasAnyEntry: !entries.isEmpty, earliestHourEver: entries.map(\.localHour).min(),
                            goalDays: h.filter(\.isGoalDay).count,
                            bestGoalStreak: StreakEngine.longestRun(h, where: \.isGoalDay),
                            hasPlus: hasPlus, awardedIDs: Set(profile.awardedSpeciesIDs))
    }

    var reef: ReefState { ReefEngine.state(reefProgress) }
    var fishToday: Int { ReefEngine.fishToday(todayEntries, goalML: goalML, isFirstDay: firstKey == todayKey) }

    var pace: PaceStatus {
        PaceLine.status(minuteOfDay: minuteOfDay, countedML: countedToday, goalML: goalML,
                        wakeMinutes: profile.reminders.wakeMinutes, bedtimeMinutes: profile.reminders.bedtimeMinutes)
    }

    var nudgesPaused: Bool { profile.reminders.pausedDayKey == todayKey || safetyTripped }

    var nextNudge: PlannedNudge? {
        guard !nudgesPaused else { return nil }
        return ReminderPlanner.next(after: minuteOfDay, settings: profile.reminders, countedML: countedToday, goalML: goalML)
    }

    var runAtMinute: Int? {
        guard let run = profile.runAt, DayBucketing.dayKey(for: run, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes) == todayKey else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.hour, .minute], from: run)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    var plan: [PlannedNudge] { ReminderPlanner.plan(profile.reminders, goalML: goalML, runAtMinute: runAtMinute) }

    /// Only while the run is still ahead today; afterwards there is nothing to top up for.
    var preRun: PreRunPlan? {
        guard runAtMinute != nil, let run = profile.runAt, run > now else { return nil }
        return PreRunPlan(runAt: run, now: now, entries: todayEntries)
    }

    var phase: DayPhase {
        let m = minuteOfDay, r = profile.reminders
        if m >= r.quietFromMinutes || m < r.quietUntilMinutes { return countedToday >= goalML ? .goalDone : .night }
        if countedToday >= goalML, m >= r.quietFromMinutes - 120 { return .goalDone }
        if countedToday == 0 { return .morning }
        return .day
    }

    var safetyTripped: Bool {
        SafetyLimiter.trips(todayEntries, doctorLimitML: profile.doctorLimitML, countedToday: countedToday)
    }

    /// Morning-after card (75): yesterday below 80% and the streak survived on a freeze.
    var lightDayYesterday: Bool {
        guard daysOfData >= 2, let y = history.dropLast().last else { return false }
        return !y.countsForStreak
    }

    var showLightDayCard: Bool { lightDayYesterday && profile.lightDayShownKey != todayKey }

    /// Streak at risk (24): streak of 3+, today under 80%, within the evening window before quiet hours.
    var streakAtRisk: Bool {
        let m = minuteOfDay, quiet = profile.reminders.quietFromMinutes
        let needed = StreakEngine.neededForStreak(countedML: countedToday, goalML: goalML)
        return streakYesterday >= 3 && needed > 0 && m >= quiet - 90 && m < quiet - 15
    }

    /// Streak ending yesterday, for screens shown before today counts.
    var streakYesterday: Int { StreakEngine.currentStreak(Array(history.dropLast())) }

    var forecast: ForecastEngine.Forecast? {
        guard let w = todayWeather else { return nil }
        let coffees = todayEntries.filter { $0.kind == .coffee }.count
        let coffee = todayEntries.last { $0.kind == .coffee }?.factorPercent ?? DrinkKind.coffee.defaultFactorPercent
        return ForecastEngine.forecast(input: profile.goalInput, weather: w,
                                       wakeHour: profile.reminders.wakeMinutes / 60, bedHour: profile.reminders.bedtimeMinutes / 60,
                                       coffeesToday: coffees, coffeePercent: coffee, runAt: runAtMinute == nil ? nil : profile.runAt, unit: unit)
    }

    var weekKeyStart: String { ChallengeEngine.weekStart(todayKey) }

    var weekEntries: [DrinkEntry] { entries.filter { $0.dayKey >= weekKeyStart && $0.dayKey <= todayKey } }

    func challengeProgress(_ c: Challenge) -> Int {
        let priorStart = DayBucketing.key(weekKeyStart, addingDays: -14)
        let prior = entries.filter { $0.dayKey >= priorStart && $0.dayKey < weekKeyStart }
        let partnerWeek = duo.partners.first.map { p in
            p.history.filter { $0.key >= weekKeyStart }.reduce(0) { $0 + $1.value * goalML / 100 }
        } ?? 0
        return ChallengeEngine.progress(c, week: weekEntries, prior: prior, goalML: goalML, partnerWeekML: partnerWeek,
                                        wakeMinutes: profile.reminders.wakeMinutes, bedMinutes: profile.reminders.bedtimeMinutes)
    }

    var myPercents: [String: Int] { Dictionary(uniqueKeysWithValues: history.map { ($0.dayKey, $0.percent) }) }

    var pearlKeys: [String] {
        guard let partner = duo.partners.first else { return [] }
        return PearlEngine.pearlDays(mine: myPercents, theirs: partner.history)
    }

    // MARK: - Ledger writes

    @discardableResult
    func log(_ kind: DrinkKind, volumeML: Int, at date: Date? = nil, source: EntrySource = .manual, note: String? = nil,
             factorPercent: Int? = nil) -> DrinkEntry {
        // A notification button logs in the background, where the clock has stood still since the app was last open.
        tick()
        let volume = min(max(volumeML, 1), 2_000)
        let foundBefore = reef.foundIDs
        let fishBefore = fishToday
        let wasAtGoal = countedToday >= goalML
        let wasSafe = !safetyTripped
        let factor = factorPercent ?? profile.presets.first { $0.kind == kind }?.factorPercent
        let entry = DrinkEntry(kind: kind, volumeML: volume, factorPercent: factor, loggedAt: date ?? now, timeZone: timeZone,
                               dayStartMinutes: profile.dayStartMinutes, source: source, note: note)
        context.insert(DrinkEntryRecord(entry, now: now))
        save()
        reload()
        logCount += 1
        awardChallengePrizes()

        let newSpecies = ReefCatalog.species.first { reef.foundIDs.contains($0.id) && !foundBefore.contains($0.id) }
        var message = "+\(fmt(volume))"
        if let newSpecies {
            message += " · A \(newSpecies.name) joined your reef"
        } else if fishToday > fishBefore {
            message += " · A new fish joined your reef"
        }
        toast = Toast(message: message, entryID: entry.id)

        if wasSafe, safetyTripped, profile.safetyShownDayKey != todayKey {
            updateProfile { $0.safetyShownDayKey = todayKey }
            moment = .safety
        } else if entry.dayKey == todayKey, !wasAtGoal, countedToday >= goalML, profile.celebratedDayKey != todayKey {
            celebration = Celebration(reachedAt: now, countedML: countedToday, streak: streak)
            updateProfile { $0.celebratedDayKey = todayKey }
        }
        afterWrite()
        return entry
    }

    /// Reverses a log: tombstones the entry and its Health sample; fish, streak and reef follow because they are derived.
    func undo(_ id: UUID) {
        delete(id)
        if countedToday < goalML, profile.celebratedDayKey == todayKey {
            updateProfile { $0.celebratedDayKey = nil }
        }
        toast = nil
    }

    func update(_ entry: DrinkEntry) {
        guard let record = record(for: entry.id) else { return }
        tick()
        var edited = entry
        edited.countedML = HydrationCatalog.counted(volumeML: entry.volumeML, factorPercent: entry.factorPercent)
        edited.dayKey = DayBucketing.dayKey(for: entry.loggedAt, timeZone: TimeZone(identifier: entry.tzID) ?? timeZone,
                                            dayStartMinutes: profile.dayStartMinutes)
        record.apply(edited, now: now)
        save()
        reload()
        afterWrite()
    }

    func delete(_ id: UUID) {
        guard let record = record(for: id) else { return }
        tick()
        record.deletedAt = now
        record.updatedAt = now
        save()
        reload()
        afterWrite()
    }

    func undoLast() -> DrinkEntry? {
        guard let last = todayEntries.last else { return nil }
        undo(last.id)
        return last
    }

    /// Screen 24: use a banked freeze on today.
    func useFreezeToday() {
        guard freezes.freezesLeft > 0 else { return }
        updateProfile { $0.frozenDayKeys.append(todayKey) }
    }

    func pauseNudgesToday(_ paused: Bool) {
        updateProfile { $0.reminders.pausedDayKey = paused ? todayKey : nil }
        replanNudges()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
    }

    func saveCheckIn(level: Int) {
        let by2PM = todayEntries.filter { $0.localHour < 14 }.reduce(0) { $0 + $1.countedML }
        updateProfile {
            $0.energyCheckIns.removeAll { $0.dayKey == todayKey }
            $0.energyCheckIns.append(EnergyCheckIn(dayKey: todayKey, level: level, countedBy2PM: by2PM))
        }
    }

    /// Changing the day start re-buckets every entry from its stored instant and time zone (37).
    func changeDayStart(_ minutes: Int) {
        updateProfile { $0.dayStartMinutes = minutes }
        let all = (try? context.fetch(FetchDescriptor<DrinkEntryRecord>())) ?? []
        for record in all {
            record.dayKey = DayBucketing.dayKey(for: record.loggedAt, timeZone: TimeZone(identifier: record.tzID) ?? timeZone,
                                                dayStartMinutes: minutes)
        }
        save()
        reload()
        afterWrite()
    }

    /// Challenge prizes are append-only reef events: awarding twice is a no-op (8.11).
    private func awardChallengePrizes() {
        for c in ChallengeEngine.all where profile.joinedChallengeIDs.contains(c.id) {
            guard let prize = c.prizeSpeciesID, !profile.awardedSpeciesIDs.contains(prize), challengeProgress(c) >= c.target else { continue }
            updateProfile { $0.awardedSpeciesIDs.append(prize) }
        }
        if pearlKeys.filter({ $0.hasPrefix(String(todayKey.prefix(7))) }).count >= PearlEngine.turtlePearls.value,
           !profile.awardedSpeciesIDs.contains("seaTurtle") {
            updateProfile { $0.awardedSpeciesIDs.append("seaTurtle") }
        }
    }

    private func afterWrite() {
        replanNudges()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
        let snapshot = LedgerService.snapshot(in: context, now: now, timeZone: timeZone)
        Task { await SipActivityController.update(snapshot) }
        Task { await publishDuo() }
        Task { await syncHealth() }
        sendToday()
    }

    func sendToday() {
        guard !isFixture else { return }
        WatchLink.shared.sendToday(goalML: goalML, countedML: countedToday, dayKey: todayKey, unit: unit, dayStartMinutes: profile.dayStartMinutes)
    }

    /// Fixtures stay out of Health: their drinks are made up and their clock is pinned.
    func syncHealth() async {
        guard !isFixture else { return }
        await health.sync(context, writes: profile.healthWrite)
    }

    func publishDuo() async {
        guard profile.shareWithDuo else {
            // Tried again at each chance until the last shared day is gone.
            if SharedStore.defaults.bool(forKey: SharedStore.Keys.duoPublished), await duo.stopPublishing(), !profile.shareWithDuo {
                SharedStore.defaults.set(false, forKey: SharedStore.Keys.duoPublished)
            }
            return
        }
        guard !isFixture else { return }
        SharedStore.defaults.set(true, forKey: SharedStore.Keys.duoPublished)
        await duo.publish(DaySnapshot(displayName: profile.duoDisplayName.isEmpty ? profile.displayName : profile.duoDisplayName,
                                      dayKey: todayKey, percent: percentToday, streak: streak, updatedAt: now))
    }

    // MARK: - Profile

    func updateProfile(_ change: (inout Profile) -> Void) {
        var copy = profile
        change(&copy)
        guard copy != profile else { return }
        let before = profile
        profile = copy
        saveProfile()
        SharedStore.defaults.set(profile.iCloudSync, forKey: SharedStore.Keys.iCloudSync)
        // What nudges, widgets, the Live Activity and the Watch show, so they follow a setting without waiting for a drink.
        if copy.onboardingDone, !before.onboardingDone || copy.goalInput != before.goalInput || copy.reminders != before.reminders
            || copy.volumeUnit != before.volumeUnit || copy.runAt != before.runAt || copy.dayStartMinutes != before.dayStartMinutes
            || copy.weatherOn != before.weatherOn {
            settingsChange?.cancel()
            settingsChange = Task {
                // A held stepper changes the goal many times a second; only where it stops matters.
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { afterWrite() }
            }
        }
    }

    func finishOnboarding() {
        updateProfile {
            $0.onboardingDone = true
            $0.onboardingStep = 0
        }
        selectedTab = .today
    }

    /// Screen 53: removes every drink, the profile, Health samples Sip wrote, notifications,
    /// Live Activities, widget data and preferences, then returns to onboarding.
    func deleteAllData() async {
        // Read first: a drink arriving while Health is being cleared reloads the profile, which is empty by then.
        let hadCloud = profile.iCloudSync
        do {
            try context.delete(model: DrinkEntryRecord.self)
            try context.delete(model: ProfileRecord.self)
            try context.save()
        } catch {
            Self.log.error("Delete all failed: \(error.localizedDescription, privacy: .public)")
        }
        // After the drinks, so a sync running now finds nothing to write again.
        await health.deleteAllWritten()
        nudges.cancelAll()
        weather.forget()
        await SipActivityController.endAll()
        for key in [SharedStore.Keys.iCloudSync, SharedStore.Keys.pendingRoute, SharedStore.Keys.syncError,
                    SharedStore.Keys.nudgesSentDay, SharedStore.Keys.nudgesSentCount, SharedStore.Keys.weatherCache] {
            SharedStore.defaults.removeObject(forKey: key)
        }
        if hadCloud { await deleteCloudZone() }
        // Offline, a partner could still read the last shared day, so this is finished when Sip next opens.
        SharedStore.defaults.set(await !duo.endAll(), forKey: SharedStore.Keys.duoEndPending)
        profile = Profile()
        profile.createdAt = now
        saveProfile()
        toast = nil
        celebration = nil
        moment = nil
        selectedTab = .today
        reload()
        sendToday()
        WidgetCenter.shared.reloadAllTimelines()
        if UIApplication.shared.alternateIconName != nil { try? await UIApplication.shared.setAlternateIconName(nil) }
    }

    /// The SwiftData mirror zone. Unverified until run against a real container (13.1).
    private func deleteCloudZone() async {
        guard SharedStore.cloudKitSigned else { return }
        let container = CKContainer(identifier: SharedStore.cloudContainer)
        _ = try? await container.privateCloudDatabase.deleteRecordZone(withID: .init(zoneName: "com.apple.coredata.cloudkit.zone"))
    }

    /// Inserts fixture data without toasts or celebrations. Used by `-SipFixture` only.
    func seed(_ seeded: [DrinkEntry], profile seededProfile: Profile) {
        for entry in seeded { context.insert(DrinkEntryRecord(entry, now: now)) }
        profile = seededProfile
        saveProfile()
        reload()
    }

    func seedExtra(_ entry: DrinkEntry) {
        context.insert(DrinkEntryRecord(entry, now: now))
        save()
        reload()
    }

    func replanNudges() {
        nudges.replan(profile: profile, goalML: goalML, countedToday: countedToday, minuteOfDay: minuteOfDay, now: now,
                      timeZone: timeZone, paused: nudgesPaused, streak: streak, streakNeeded: StreakEngine.neededForStreak(countedML: countedToday, goalML: goalML),
                      runAtMinute: runAtMinute, preRunRemaining: preRun?.remainingML)
        Task { notificationStatus = await nudges.status() }
    }

    /// A new forecast can raise the goal, so what shows the goal outside the app follows.
    func refreshWeather() async {
        // After midnight Sip's day goes on until its start, and a new forecast would be for the next one.
        let nextDayBegan = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: 0) != todayKey
        if profile.weatherOn, todayWeather != nil, nextDayBegan { return }
        let before = todayWeather
        await weather.refresh(enabled: profile.weatherOn)
        if todayWeather != before { afterWrite() }
    }

    /// "Delete everything" while offline leaves circles open. They end before anything new is shared, or a new one would end with them.
    func finishEndingDuo() async -> Bool {
        guard SharedStore.defaults.bool(forKey: SharedStore.Keys.duoEndPending) else { return true }
        guard await duo.endAll() else { return false }
        SharedStore.defaults.set(false, forKey: SharedStore.Keys.duoEndPending)
        return true
    }

    func refreshDuo() async {
        guard await finishEndingDuo() else { return }
        await duo.refresh()
        // Shown in the app, so it needs no notification permission and wakes nobody in quiet hours.
        if moment == nil, celebration == nil, canShowSheet, duo.takeSplash() { moment = .splash }
        // What could not go out while offline goes now.
        await publishDuo()
    }

    func acceptInvite(_ invite: CKShare.Metadata) async {
        var joined = false
        if await finishEndingDuo() { joined = await duo.accept(invite) }
        if joined { await publishDuo() }
        toast = Toast(message: joined ? "You joined the circle" : "The invite did not open. Check iCloud and your connection, then open the link again.",
                      entryID: nil)
    }

    func refreshServices() async {
        tick()
        // Yesterday's pause is over.
        ControlCenter.shared.reloadAllControls()
        notificationStatus = await nudges.status()
        nudgesSentToday = await nudges.deliveredToday(now: now, timeZone: timeZone)
        await refreshWeather()
        await refreshDuo()
        await store.refresh()
        if store.justUnlocked, !profile.plusWelcomeShown {
            store.justUnlocked = false
            updateProfile { $0.plusWelcomeShown = true }
            moment = .plusWelcome
        }
    }

    /// The system review request at most once per version, after a goal moment, never after 69 (13.4).
    func maybeRequestReview() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        guard profile.lastReviewRequestVersion != version, !safetyTripped, goalDays >= 3, !isFixture,
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        updateProfile { $0.lastReviewRequestVersion = version }
        AppStore.requestReview(in: scene)
    }

    /// The drinks and the energy check-ins, one file each; empty when they could not be written.
    func exportCSV() -> [URL] {
        let url = URL.temporaryDirectory.appending(path: "Sip drinks \(todayKey).csv")
        let checkIns = URL.temporaryDirectory.appending(path: "Sip energy \(todayKey).csv")
        do {
            try CSVExport.entries(entries).write(to: url, atomically: true, encoding: .utf8)
            try CSVExport.checkIns(profile.energyCheckIns).write(to: checkIns, atomically: true, encoding: .utf8)
            return [url, checkIns]
        } catch { return [] }
    }

    var storeSizeText: String {
        let size = (try? SharedStore.storeURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    // MARK: - Storage

    /// The Watch, a widget, Siri or a control changed the ledger: nudges, the Watch's total and Health follow, as after a
    /// log in the app.
    func ledgerChangedOutside() {
        tick()
        reloadFromStore()
        if !isFixture, !onlyOnWatch.isEmpty {
            // The missing drink may just have arrived.
            onlyOnWatch = WatchLink.unknown(watchList, in: context, now: now)
            if onlyOnWatch.isEmpty, moment == .watchDiffers { moment = nil }
        }
        afterWrite()
    }

    func watchListed(_ list: [WatchLink.Transfer]) {
        watchList = list
        onlyOnWatch = WatchLink.unknown(list, in: context, now: now)
        askAboutWatch()
    }

    /// Only on screen, never over another sheet or during onboarding; asked again when the app is next opened.
    func askAboutWatch() {
        guard !isFixture, !onlyOnWatch.isEmpty else { return }
        Task {
            // The drink itself may be a moment behind the list.
            try? await Task.sleep(for: .seconds(5))
            onlyOnWatch = WatchLink.unknown(watchList, in: context, now: now)
            guard !onlyOnWatch.isEmpty, !askedAboutWatch, moment == nil, celebration == nil, profile.onboardingDone, canShowSheet else { return }
            askedAboutWatch = true
            moment = .watchDiffers
        }
    }

    /// Edit, delete and other sheets live in their own views, so `moment` alone does not know about them.
    private var canShowSheet: Bool {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        return scene?.keyWindow?.rootViewController.map { $0.presentedViewController == nil } ?? false
    }

    /// The drinks to count are added by id; the others are remembered as removed, so they are not asked about again.
    func settleWatch(adding ids: Set<UUID>) {
        for entry in onlyOnWatch {
            let leftOut = !ids.contains(entry.id)
            WatchLink.merge(entry, deleted: leftOut, in: context, now: clock())
            if leftOut, !isFixture { WatchLink.shared.send(entry, deleted: true) }
        }
        onlyOnWatch = []
        ledgerChangedOutside()
    }

    func reloadFromStore() {
        context.processPendingChanges()
        profile = loadProfile()
        reload()
    }

    private func reload() {
        let descriptor = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.deletedAt == nil },
                                                           sortBy: [SortDescriptor(\.loggedAt)])
        let before = entries
        entries = ((try? context.fetch(descriptor)) ?? []).map(\.value)
        guard !isFixture else { return }
        // The Watch shows the larger of both totals, so a drink of its own that was removed or changed here must go there too.
        for gone in before where gone.source == .watch && gone.dayKey == todayKey
            && !entries.contains(where: { $0.id == gone.id && $0.countedML == gone.countedML && $0.loggedAt == gone.loggedAt }) {
            WatchLink.shared.send(gone, deleted: true)
        }
    }

    private func record(for id: UUID) -> DrinkEntryRecord? {
        var descriptor = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func save() {
        do { try context.save() } catch {
            Self.log.error("Save failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func loadProfile() -> Profile {
        let records = (try? context.fetch(FetchDescriptor<ProfileRecord>())) ?? []
        if let record = records.first, let decoded = try? JSONDecoder().decode(Profile.self, from: record.json) {
            return decoded
        }
        var fresh = Profile()
        fresh.createdAt = now
        return fresh
    }

    private func saveProfile() {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        let records = (try? context.fetch(FetchDescriptor<ProfileRecord>())) ?? []
        if let record = records.first {
            record.json = data
            record.updatedAt = now
        } else {
            context.insert(ProfileRecord(json: data))
        }
        save()
    }
}
