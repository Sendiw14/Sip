import Foundation

/// The only data that crosses to a partner (S-01). Adding a field here must fail `SnapshotFieldTests`.
public struct DaySnapshot: Codable, Sendable, Equatable, Hashable {
    public var displayName: String
    public var dayKey: String
    public var percent: Int
    public var streak: Int
    public var updatedAt: Date

    public init(displayName: String, dayKey: String, percent: Int, streak: Int, updatedAt: Date) {
        self.displayName = displayName
        self.dayKey = dayKey
        self.percent = percent
        self.streak = streak
        self.updatedAt = updatedAt
    }
}

/// Pearls and shared streaks (section 8.12), computed locally from both sides' daily percents.
public enum PearlEngine {
    /// Days on which both reached 100%.
    public static func pearlDays(mine: [String: Int], theirs: [String: Int]) -> [String] {
        mine.keys.filter { (mine[$0] ?? 0) >= 100 && (theirs[$0] ?? 0) >= 100 }.sorted()
    }

    /// Consecutive days ending at `todayKey` (or yesterday while today is unfinished) on which both were at 80%+.
    public static func sharedStreak(mine: [String: Int], theirs: [String: Int], todayKey: String) -> Int {
        func both(_ key: String) -> Bool { (mine[key] ?? 0) >= 80 && (theirs[key] ?? 0) >= 80 }
        var key = both(todayKey) ? todayKey : DayBucketing.key(todayKey, addingDays: -1)
        var count = 0
        while both(key) {
            count += 1
            key = DayBucketing.key(key, addingDays: -1)
        }
        return count
    }

    /// Pearls needed this month for the Sea Turtle `[assumed]`.
    public static let turtlePearls = Constant(12, .figma)
}

/// A short phrase both people can compare before accepting (S-03). A human check, not authentication.
public enum PairingPhrase {
    static let words = ["WAVE", "TIDE", "REEF", "KELP", "SHELL", "CORAL", "PEARL", "DRIFT", "SPRAY", "LAGOON", "SURF", "BRINE"]

    public static func phrase(shareID: String, inviter: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in (shareID + "|" + inviter).utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        let word = words[Int(hash % UInt64(words.count))]
        let number = 1_000 + Int((hash / 97) % 9_000)
        return "\(word) \(number)"
    }
}

/// Splash limits (S-04), enforced on the client.
public enum SplashLimit {
    public static let perDay = Constant(3, .assumed)
    public static func canSend(sentToday: Int) -> Bool { sentToday < perDay.value }
}

/// Weekly challenges (section 8.12), reset Monday local. Rules run on the device from the ledger.
public struct Challenge: Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let detail: String
    public let target: Int
    public let unit: String
    public let prizeSpeciesID: String?
    public let isDuo: Bool
}

public enum ChallengeEngine {
    public static let all: [Challenge] = [
        Challenge(id: "fillLagoon", title: "Fill the lagoon", detail: "30 litres together by Sunday.", target: 30_000, unit: "ml", prizeSpeciesID: nil, isDuo: true),
        Challenge(id: "earlyBird", title: "Early bird", detail: "A glass before 8 AM on five days.", target: 5, unit: "days", prizeSpeciesID: "clownFish", isDuo: false),
        Challenge(id: "swapSoda", title: "Swap one soda", detail: "Three days with tea and no soft drink.", target: 3, unit: "days", prizeSpeciesID: "mintWrasse", isDuo: false),
        Challenge(id: "steadyRhythm", title: "Steady rhythm", detail: "A full day with no gap over three hours.", target: 1, unit: "day", prizeSpeciesID: "lanternFish", isDuo: false),
        Challenge(id: "windDown", title: "Wind down", detail: "Finish your goal before 8 PM on four days.", target: 4, unit: "days", prizeSpeciesID: "nightTetra", isDuo: false),
    ]

    /// Monday that starts the week containing `dayKey`.
    public static func weekStart(_ dayKey: String) -> String {
        let weekday = DayBucketing.weekday(of: dayKey) // 1 Sunday ... 7 Saturday
        return DayBucketing.key(dayKey, addingDays: -((weekday + 5) % 7))
    }

    /// Progress toward each challenge this week. `entries` are this week's; `prior` the 14 days before.
    public static func progress(_ challenge: Challenge, week: [DrinkEntry], prior: [DrinkEntry] = [],
                                goalML: Int, partnerWeekML: Int = 0, wakeMinutes: Int = 420, bedMinutes: Int = 1_380) -> Int {
        let byDay = Dictionary(grouping: week, by: \.dayKey)
        switch challenge.id {
        case "fillLagoon":
            return week.reduce(0) { $0 + $1.countedML } + partnerWeekML
        case "earlyBird":
            return byDay.values.filter { $0.contains { $0.localHour < 8 } }.count
        case "swapSoda":
            guard prior.contains(where: { $0.kind == .softDrink }) else { return 0 }
            return byDay.values.filter { day in day.contains { $0.kind == .tea } && !day.contains { $0.kind == .softDrink } }.count
        case "steadyRhythm":
            return byDay.values.contains { day in
                let minutes = day.map { minuteOfDay($0) }.sorted()
                guard let first = minutes.first, let last = minutes.last,
                      first <= wakeMinutes + 180, last >= bedMinutes - 180 else { return false }
                return zip(minutes, minutes.dropFirst()).allSatisfy { $1 - $0 <= 180 }
            } ? 1 : 0
        case "windDown":
            return byDay.values.filter { day in
                var sum = 0
                for e in day.sorted(by: { $0.loggedAt < $1.loggedAt }) {
                    sum += e.countedML
                    if sum >= goalML { return e.localHour < 20 }
                }
                return false
            }.count
        default:
            return 0
        }
    }

    static func minuteOfDay(_ e: DrinkEntry) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: e.tzID) ?? .current
        let c = calendar.dateComponents([.hour, .minute], from: e.loggedAt)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

/// Year totals and the month-by-month reef replay (section 8.13).
public enum YearReplay {
    public static let bathtubLitres = Constant(150, .assumed)

    public struct Month: Sendable, Equatable, Identifiable {
        public var id: Int { month }
        public let month: Int
        public let countedML: Int
        public let goalDays: Int
        public let fish: Int
        public let pearls: Int
    }

    public struct Year: Sendable, Equatable {
        public let year: Int
        public let totalML: Int
        public let months: [Month]
        public let longestStreak: Int
        public var bestMonth: Month? { months.filter { $0.countedML > 0 }.max { $0.countedML < $1.countedML } }
        public var bathtubs: Double { Double(totalML) / 1_000 / Double(YearReplay.bathtubLitres.value) }
    }

    public static func year(_ year: Int, history: [DayStatus], entries: [DrinkEntry], pearlKeys: Set<String> = []) -> Year {
        let prefix = String(format: "%04d-", year)
        let days = history.filter { $0.dayKey.hasPrefix(prefix) }
        let yearEntries = entries.filter { $0.dayKey.hasPrefix(prefix) }
        let months = (1...12).map { m -> Month in
            let mp = prefix + String(format: "%02d-", m)
            let md = days.filter { $0.dayKey.hasPrefix(mp) }
            let me = yearEntries.filter { $0.dayKey.hasPrefix(mp) }
            return Month(month: m, countedML: md.reduce(0) { $0 + $1.countedML }, goalDays: md.filter(\.isGoalDay).count,
                         fish: me.filter { $0.countedML >= SipConfig.fishMinCountedML.value }.count,
                         pearls: pearlKeys.filter { $0.hasPrefix(mp) }.count)
        }
        return Year(year: year, totalML: days.reduce(0) { $0 + $1.countedML }, months: months,
                    longestStreak: StreakEngine.longestRun(days) { $0.countsForStreak })
    }
}

extension InsightsEngine {
    /// Counted ml per drink group (57), largest first.
    public static func mix(_ entries: [DrinkEntry]) -> [(group: String, ml: Int)] {
        Dictionary(grouping: entries, by: { $0.kind.mixGroup })
            .map { (group: $0.key, ml: $0.value.reduce(0) { $0 + $1.countedML }) }
            .filter { $0.ml > 0 }
            .sorted { $0.ml > $1.ml }
    }
}
