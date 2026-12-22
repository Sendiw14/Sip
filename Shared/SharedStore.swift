import Foundation
import OSLog
import SipCore
import SwiftData

/// One store for the app, widgets, controls, intents and notification actions (section 11).
/// It lives in the App Group container so every process reads the same numbers.
enum SharedStore {
    static let appGroup = "group.\(baseID)"
    static let cloudContainer = "iCloud.\(baseID)"

    /// "com.example.sip" from any of Sip's bundle ids (app, widgets, Watch), so a build with another
    /// identifier prefix (SIP_ID_PREFIX) finds its own App Group and container.
    static let baseID = baseID(from: Bundle.main.bundleIdentifier ?? "com.example.sip")

    /// False in a build signed without iCloud (`SIP_SIGNING=personal`): creating a `CKContainer` then traps.
    static let cloudKitSigned = (Bundle.main.object(forInfoDictionaryKey: "SipCloudKit") as? String) == "YES"

    static func baseID(from bundleID: String) -> String {
        let parts = bundleID.split(separator: ".")
        guard let sip = parts.firstIndex(of: "sip") else { return "com.example.sip" }
        return parts[...sip].joined(separator: ".")
    }
    static let log = Logger(subsystem: "com.example.sip", category: "store")

    /// App Group defaults for the few values other processes need before opening the store.
    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    /// The context Watch transfers are merged into; set by whichever app process owns the store.
    @MainActor static var linkContext: ModelContext?

    /// Writes the ledger's changes to Apple Health. Set by the app, the only process with Health access; a drink added in
    /// another process goes in when the app next runs.
    @MainActor static var syncHealth: (() async -> Void)?

    static var storeURL: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appending(path: "Sip.store")
    }

    /// Opens the shared store. iCloud mirroring is used only when the person turned it on (14, 39)
    /// and the container opens; otherwise the store stays local and Sip works fully offline.
    static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema(SipSchema.models)
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        if defaults.bool(forKey: Keys.iCloudSync) {
            do {
                let config = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .private(cloudContainer))
                return try ModelContainer(for: schema, configurations: config)
            } catch {
                log.error("iCloud store failed, using local: \(error.localizedDescription, privacy: .public)")
                defaults.set(error.localizedDescription, forKey: Keys.syncError)
            }
        }
        let config = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: config)
    }

    enum Keys {
        static let iCloudSync = "iCloudSync"
        static let syncError = "syncError"
        static let hasPlus = "hasPlus"
        static let plusExpiry = "plusExpiry"
        static let pendingRoute = "pendingRoute"
        static let healthSyncedThrough = "healthSyncedThrough"
        static let nudgesSentDay = "nudgesSentDay"
        static let nudgesSentCount = "nudgesSentCount"
    }

    /// Last known Plus entitlement, cached for widgets and offline use (13.3).
    static var hasPlus: Bool {
        get {
            guard defaults.bool(forKey: Keys.hasPlus) else { return false }
            if let expiry = defaults.object(forKey: Keys.plusExpiry) as? Date { return expiry > .now }
            return true
        }
        set { defaults.set(newValue, forKey: Keys.hasPlus) }
    }
}

/// What a surface shows: computed from the store, never kept anywhere else.
struct LedgerSnapshot: Sendable {
    var countedML: Int
    var goalML: Int
    var entries: [DrinkEntry]
    var nextNudge: PlannedNudge?
    var unit: VolumeUnit
    var streak: Int
    var fish: Int
    var hasPlus: Bool
    var now: Date

    var percent: Int { goalML > 0 ? countedML * 100 / goalML : 0 }
    var progress: Double { goalML > 0 ? min(1, Double(countedML) / Double(goalML)) : 0 }
    var leftML: Int { max(0, goalML - countedML) }

    var nextSipText: String? {
        guard let next = nextNudge else { return nil }
        return Self.clock(next.minuteOfDay)
    }

    static func clock(_ minutes: Int) -> String {
        var c = DateComponents()
        c.hour = minutes / 60
        c.minute = minutes % 60
        let date = Calendar(identifier: .gregorian).date(from: c) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    static let placeholder = LedgerSnapshot(countedML: 1_450, goalML: 2_500, entries: [], nextNudge: PlannedNudge(minuteOfDay: 990, suggestedML: 250),
                                            unit: .ml, streak: 12, fish: 6, hasPlus: true, now: .now)
}

/// The one write path outside the app's own model: intents, widgets, controls and notification actions.
@MainActor
enum LedgerService {
    /// An identical entry from the same source inside 3 seconds is a Siri or tap retry and is ignored (11.5).
    static let dedupeSeconds: TimeInterval = 3

    static func profile(in context: ModelContext) -> Profile {
        let records = (try? context.fetch(FetchDescriptor<ProfileRecord>())) ?? []
        return records.first.flatMap { try? JSONDecoder().decode(Profile.self, from: $0.json) } ?? Profile()
    }

    static func entries(in context: ModelContext, dayKey: String? = nil) -> [DrinkEntry] {
        let descriptor: FetchDescriptor<DrinkEntryRecord>
        if let dayKey {
            descriptor = FetchDescriptor(predicate: #Predicate { $0.deletedAt == nil && $0.dayKey == dayKey }, sortBy: [SortDescriptor(\.loggedAt)])
        } else {
            descriptor = FetchDescriptor(predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.loggedAt)])
        }
        return ((try? context.fetch(descriptor)) ?? []).map(\.value)
    }

    @discardableResult
    static func log(_ kind: DrinkKind, volumeML: Int, source: EntrySource, in context: ModelContext,
                    now: Date = .now, timeZone: TimeZone = .current) -> DrinkEntry? {
        let profile = profile(in: context)
        let volume = min(max(volumeML, 1), 2_000)
        let since = now.addingTimeInterval(-dedupeSeconds)
        let sourceID = source.rawValue, kindID = kind.rawValue
        let recent = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate {
            $0.deletedAt == nil && $0.loggedAt >= since && $0.source == sourceID && $0.kindID == kindID && $0.volumeML == volume
        })
        if let count = try? context.fetchCount(recent), count > 0 { return nil }
        let factor = profile.presets.first { $0.kind == kind }?.factorPercent
        let entry = DrinkEntry(kind: kind, volumeML: volume, factorPercent: factor, loggedAt: now, timeZone: timeZone,
                               dayStartMinutes: profile.dayStartMinutes, source: source)
        context.insert(DrinkEntryRecord(entry, now: now))
        try? context.save()
        return entry
    }

    /// Tombstones the most recent entry of today. Returns it so callers can describe what was undone.
    @discardableResult
    static func undoLast(in context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) -> DrinkEntry? {
        let profile = profile(in: context)
        let today = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes)
        var descriptor = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.deletedAt == nil && $0.dayKey == today },
                                                           sortBy: [SortDescriptor(\.loggedAt, order: .reverse)])
        descriptor.fetchLimit = 1
        guard let record = try? context.fetch(descriptor).first else { return nil }
        record.deletedAt = now
        record.updatedAt = now
        try? context.save()
        return record.value
    }

    static func setPaused(_ paused: Bool, in context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) {
        var profile = profile(in: context)
        let today = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes)
        profile.reminders.pausedDayKey = paused ? today : nil
        save(profile, in: context, now: now)
    }

    static func isPaused(in context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) -> Bool {
        let profile = profile(in: context)
        let today = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes)
        return profile.reminders.pausedDayKey == today
    }

    static func save(_ profile: Profile, in context: ModelContext, now: Date = .now) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        let records = (try? context.fetch(FetchDescriptor<ProfileRecord>())) ?? []
        if let record = records.first {
            record.json = data
            record.updatedAt = now
        } else {
            context.insert(ProfileRecord(json: data))
        }
        try? context.save()
    }

    static func snapshot(in context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) -> LedgerSnapshot {
        let profile = profile(in: context)
        let today = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes)
        let all = entries(in: context)
        let todayEntries = all.filter { $0.dayKey == today }
        let goal = GoalEngine.goal(profile.goalInput).goalML
        let counted = todayEntries.reduce(0) { $0 + $1.countedML }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)

        var totals: [String: Int] = [:]
        for e in all { totals[e.dayKey, default: 0] += e.countedML }
        let first = all.map(\.dayKey).min() ?? today
        let days = (0...max(0, DayBucketing.days(from: first, to: today))).map {
            let key = DayBucketing.key(first, addingDays: $0)
            return DayStatus(dayKey: key, countedML: totals[key] ?? 0, goalML: goal)
        }
        let frozen = FreezeEngine.apply(days, manual: Set(profile.frozenDayKeys), auto: profile.autoFreeze).frozenKeys
        let streak = StreakEngine.currentStreak(days.map { DayStatus(dayKey: $0.dayKey, countedML: $0.countedML, goalML: goal, frozen: frozen.contains($0.dayKey)) })

        return LedgerSnapshot(countedML: counted, goalML: goal, entries: todayEntries,
                              nextNudge: ReminderPlanner.next(after: minute, settings: profile.reminders, countedML: counted, goalML: goal),
                              unit: profile.volumeUnit, streak: streak,
                              fish: ReefEngine.fishToday(todayEntries, goalML: goal, isFirstDay: first == today),
                              hasPlus: SharedStore.hasPlus, now: now)
    }
}
