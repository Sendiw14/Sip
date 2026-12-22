import Foundation

public enum EntrySource: String, Sendable, Codable {
    case manual, widget, watch, siri, control, notification, scan, camera, askSip, tilt, health
}

/// One logged drink. `countedML` and `factorPercent` are stored so history stays stable.
public struct DrinkEntry: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var kind: DrinkKind
    public var volumeML: Int
    public var factorPercent: Int
    public var countedML: Int
    public var loggedAt: Date
    public var tzID: String
    public var dayKey: String
    public var source: EntrySource
    public var note: String?

    public init(id: UUID = UUID(), kind: DrinkKind, volumeML: Int, factorPercent: Int? = nil,
                loggedAt: Date, timeZone: TimeZone, dayStartMinutes: Int,
                source: EntrySource = .manual, note: String? = nil) {
        let factor = factorPercent ?? kind.defaultFactorPercent
        self.id = id
        self.kind = kind
        self.volumeML = volumeML
        self.factorPercent = factor
        self.countedML = HydrationCatalog.counted(volumeML: volumeML, factorPercent: factor)
        self.loggedAt = loggedAt
        self.tzID = timeZone.identifier
        self.dayKey = DayBucketing.dayKey(for: loggedAt, timeZone: timeZone, dayStartMinutes: dayStartMinutes)
        self.source = source
        self.note = note
    }

    /// Local hour of day at the place it was logged.
    public var localHour: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: tzID) ?? .current
        return calendar.component(.hour, from: loggedAt)
    }
}

/// The person's settings. One record, stored on the device.
/// Decoding tolerates missing keys so new fields never wipe an older profile.
public struct Profile: Codable, Sendable, Equatable {
    public var displayName: String = ""
    public var weightKg: Double = 63
    public var activity: Activity = .active
    public var climate: Climate = .warm
    public var useWorkouts: Bool = false
    public var customGoalML: Int?
    public var doctorLimitML: Int?
    public var glassML: Int = SipConfig.defaultGlassML.value
    public var dayStartMinutes: Int = 4 * 60
    public var reminders = ReminderSettings()
    public var onboardingStep: Int = 0
    public var onboardingDone: Bool = false
    public var createdAt: Date = .distantPast
    public var celebratedDayKey: String?

    // Streak freezes (8.4).
    public var autoFreeze: Bool = true
    public var frozenDayKeys: [String] = []
    // Reef events: species awarded by challenges or gifts, append-only (8.11).
    public var awardedSpeciesIDs: [String] = []
    public var reefTheme: ReefTheme = .coral

    // Display (37, 11).
    public var volumeUnit: VolumeUnit = .ml
    public var progressStyle: ProgressStyle = .amount
    public var appearance: Appearance = .auto
    public var appIcon: String?

    // Sources and sharing (10, 39).
    public var healthWrite: Bool = false
    public var weatherOn: Bool = false
    public var sleepOn: Bool = false
    public var iCloudSync: Bool = false
    public var shareWithDuo: Bool = true
    public var duoDisplayName: String = ""

    // Drinks and cups (09, 36).
    public var presets: [DrinkPreset] = DrinkPreset.defaults
    public var bottles: [BottleProfile] = []

    // Moments shown once.
    public var safetyShownDayKey: String?
    public var lightDayShownKey: String?
    public var plusWelcomeShown: Bool = false
    public var longPressHintShown: Bool = false
    public var lastReviewRequestVersion: String?

    public var energyCheckIns: [EnergyCheckIn] = []
    public var recentSearches: [String] = []
    public var runAt: Date?
    public var joinedChallengeIDs: [String] = []
    public var challengeWeekKey: String?

    public init() {}

    public var goalInput: GoalInput {
        GoalInput(weightKg: weightKg, activity: activity, climate: climate, hotDayExtraOn: reminders.adaptToHeat,
                  customGoalML: customGoalML, doctorLimitML: doctorLimitML)
    }

    private enum CodingKeys: String, CodingKey {
        case displayName, weightKg, activity, climate, useWorkouts, customGoalML, doctorLimitML, glassML,
             dayStartMinutes, reminders, onboardingStep, onboardingDone, createdAt, celebratedDayKey,
             autoFreeze, frozenDayKeys, awardedSpeciesIDs, reefTheme, volumeUnit, progressStyle, appearance,
             appIcon, healthWrite, weatherOn, sleepOn, iCloudSync, shareWithDuo, duoDisplayName, presets,
             bottles, safetyShownDayKey, lightDayShownKey, plusWelcomeShown, longPressHintShown,
             lastReviewRequestVersion, energyCheckIns, recentSearches, runAt, joinedChallengeIDs, challengeWeekKey
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        displayName = v(.displayName, d.displayName)
        weightKg = v(.weightKg, d.weightKg)
        activity = v(.activity, d.activity)
        climate = v(.climate, d.climate)
        useWorkouts = v(.useWorkouts, d.useWorkouts)
        customGoalML = try? c.decodeIfPresent(Int.self, forKey: .customGoalML)
        doctorLimitML = try? c.decodeIfPresent(Int.self, forKey: .doctorLimitML)
        glassML = v(.glassML, d.glassML)
        dayStartMinutes = v(.dayStartMinutes, d.dayStartMinutes)
        reminders = v(.reminders, d.reminders)
        onboardingStep = v(.onboardingStep, d.onboardingStep)
        onboardingDone = v(.onboardingDone, d.onboardingDone)
        createdAt = v(.createdAt, d.createdAt)
        celebratedDayKey = try? c.decodeIfPresent(String.self, forKey: .celebratedDayKey)
        autoFreeze = v(.autoFreeze, d.autoFreeze)
        frozenDayKeys = v(.frozenDayKeys, d.frozenDayKeys)
        awardedSpeciesIDs = v(.awardedSpeciesIDs, d.awardedSpeciesIDs)
        reefTheme = v(.reefTheme, d.reefTheme)
        volumeUnit = v(.volumeUnit, d.volumeUnit)
        progressStyle = v(.progressStyle, d.progressStyle)
        appearance = v(.appearance, d.appearance)
        appIcon = try? c.decodeIfPresent(String.self, forKey: .appIcon)
        healthWrite = v(.healthWrite, d.healthWrite)
        weatherOn = v(.weatherOn, d.weatherOn)
        sleepOn = v(.sleepOn, d.sleepOn)
        iCloudSync = v(.iCloudSync, d.iCloudSync)
        shareWithDuo = v(.shareWithDuo, d.shareWithDuo)
        duoDisplayName = v(.duoDisplayName, d.duoDisplayName)
        presets = v(.presets, d.presets)
        bottles = v(.bottles, d.bottles)
        safetyShownDayKey = try? c.decodeIfPresent(String.self, forKey: .safetyShownDayKey)
        lightDayShownKey = try? c.decodeIfPresent(String.self, forKey: .lightDayShownKey)
        plusWelcomeShown = v(.plusWelcomeShown, d.plusWelcomeShown)
        longPressHintShown = v(.longPressHintShown, d.longPressHintShown)
        lastReviewRequestVersion = try? c.decodeIfPresent(String.self, forKey: .lastReviewRequestVersion)
        energyCheckIns = v(.energyCheckIns, d.energyCheckIns)
        recentSearches = v(.recentSearches, d.recentSearches)
        runAt = try? c.decodeIfPresent(Date.self, forKey: .runAt)
        joinedChallengeIDs = v(.joinedChallengeIDs, d.joinedChallengeIDs)
        challengeWeekKey = try? c.decodeIfPresent(String.self, forKey: .challengeWeekKey)
    }
}

public enum ReefTheme: String, Codable, Sendable, CaseIterable, Identifiable {
    case coral, kelp, lagoon, night
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .coral: "Coral reef"
        case .kelp: "Kelp forest"
        case .lagoon: "Lagoon"
        case .night: "Night reef"
        }
    }
}

public enum Appearance: String, Codable, Sendable, CaseIterable, Identifiable {
    case auto, light, dark
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public enum ReminderStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case gentle, balanced, nudgy
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
    /// Target nudges per day before the `maxPerDay` cap `[assumed]`.
    public var targetCount: Int {
        switch self {
        case .gentle: 4
        case .balanced: 6
        case .nudgy: 8
        }
    }
}

/// Reminder window and limits (section 8.6, C-07).
public struct ReminderSettings: Codable, Sendable, Equatable {
    public var wakeMinutes: Int = 7 * 60
    public var bedtimeMinutes: Int = 23 * 60
    public var quietFromMinutes: Int = 22 * 60
    public var quietUntilMinutes: Int = 7 * 60
    public var maxPerDay: Int = 6
    public var minGapMinutes: Int = 60
    public var enabled: Bool = false
    public var style: ReminderStyle = .balanced
    public var onlyWhenBehind: Bool = false
    public var quietAfterGoal: Bool = true
    public var quietInMeetings: Bool = false
    public var adaptToHeat: Bool = true
    public var streakRiskOn: Bool = true
    public var recapOn: Bool = false
    /// Day key until which nudges are paused ("Stop for today").
    public var pausedDayKey: String?
    public init() {}

    private enum CodingKeys: String, CodingKey {
        case wakeMinutes, bedtimeMinutes, quietFromMinutes, quietUntilMinutes, maxPerDay, minGapMinutes, enabled,
             style, onlyWhenBehind, quietAfterGoal, quietInMeetings, adaptToHeat, streakRiskOn, recapOn, pausedDayKey
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ReminderSettings()
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        wakeMinutes = v(.wakeMinutes, d.wakeMinutes)
        bedtimeMinutes = v(.bedtimeMinutes, d.bedtimeMinutes)
        quietFromMinutes = v(.quietFromMinutes, d.quietFromMinutes)
        quietUntilMinutes = v(.quietUntilMinutes, d.quietUntilMinutes)
        maxPerDay = v(.maxPerDay, d.maxPerDay)
        minGapMinutes = v(.minGapMinutes, d.minGapMinutes)
        enabled = v(.enabled, d.enabled)
        style = v(.style, d.style)
        onlyWhenBehind = v(.onlyWhenBehind, d.onlyWhenBehind)
        quietAfterGoal = v(.quietAfterGoal, d.quietAfterGoal)
        quietInMeetings = v(.quietInMeetings, d.quietInMeetings)
        adaptToHeat = v(.adaptToHeat, d.adaptToHeat)
        streakRiskOn = v(.streakRiskOn, d.streakRiskOn)
        recapOn = v(.recapOn, d.recapOn)
        pausedDayKey = try? c.decodeIfPresent(String.self, forKey: .pausedDayKey)
    }
}

/// A drink preset on 09 and 36: user overrides on top of the catalog defaults.
public struct DrinkPreset: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var kind: DrinkKind
    public var sizeML: Int
    public var factorPercent: Int
    public var colorHex: UInt32
    public var starred: Bool

    public init(id: UUID = UUID(), name: String, kind: DrinkKind, sizeML: Int, factorPercent: Int? = nil,
                colorHex: UInt32 = 0x3B9BFF, starred: Bool = false) {
        self.id = id
        self.name = name
        self.kind = kind
        self.sizeML = sizeML
        self.factorPercent = factorPercent ?? kind.defaultFactorPercent
        self.colorHex = colorHex
        self.starred = starred
    }

    public var countedML: Int { HydrationCatalog.counted(volumeML: sizeML, factorPercent: factorPercent) }

    /// Seeded from the factor table on 71 (C-04). Ids are fixed so seeds stay stable across launches.
    public static let defaults: [DrinkPreset] = DrinkKind.allCases.enumerated().map { index, kind in
        DrinkPreset(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1))!,
                    name: kind.displayName, kind: kind, sizeML: kind.defaultSizeML,
                    colorHex: kind.colorHex, starred: kind == .water || kind == .coffee || kind == .tea)
    }
}

/// A saved bottle for Scan bottle (G-09).
public struct BottleProfile: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var capacityML: Int
    public init(id: UUID = UUID(), name: String, capacityML: Int) {
        self.id = id
        self.name = name
        self.capacityML = capacityML
    }
}

/// One afternoon energy check-in (22). Level 1 Drained to 5 Sharp.
public struct EnergyCheckIn: Codable, Sendable, Equatable, Hashable {
    public var dayKey: String
    public var level: Int
    public var countedBy2PM: Int
    public init(dayKey: String, level: Int, countedBy2PM: Int) {
        self.dayKey = dayKey
        self.level = level
        self.countedBy2PM = countedBy2PM
    }
}

/// One day of the ledger, summarised.
public struct DayStatus: Sendable, Equatable {
    public let dayKey: String
    public let countedML: Int
    public let goalML: Int
    public let frozen: Bool

    public init(dayKey: String, countedML: Int, goalML: Int, frozen: Bool = false) {
        self.dayKey = dayKey
        self.countedML = countedML
        self.goalML = goalML
        self.frozen = frozen
    }

    public var percent: Int { goalML > 0 ? countedML * 100 / goalML : 0 }
    public var countsForStreak: Bool { countedML * 100 >= goalML * SipConfig.streakThresholdPercent.value }
    public var isGoalDay: Bool { goalML > 0 && countedML >= goalML }
}
