import Foundation

/// How a species is found (section 8.11).
public enum UnlockRule: Sendable, Equatable {
    case firstGlass
    case beforeHour(Int)
    case goalDays(Int)
    case goalStreak(Int)
    case challengePrize(String)
    case plusWelcome

    public var description: String {
        switch self {
        case .firstGlass: "Log your first glass of the day"
        case .beforeHour(let h): "Log a glass before \(h) AM"
        case .goalDays(let n): "Reach your goal on \(n) day\(n == 1 ? "" : "s")"
        case .goalStreak(let n): "Hit your goal \(n) days running"
        case .challengePrize(let name): "Win the \(name) challenge"
        case .plusWelcome: "A welcome gift with Sip Plus"
        }
    }
}

public struct Species: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let rule: UnlockRule
    /// Body and fin colours as 0xRRGGBB, drawn in code by the app.
    public let bodyHex: UInt32
    public let finHex: UInt32
    /// 0 = slim, 1 = round, 2 = long.
    public let shape: Int
}

public enum ReefCatalog {
    /// Four species (Amber Goby, Dusk Snapper, Sand Darter, Kelp Pipefish) are original names for the hidden slots.
    public static let species: [Species] = [
        Species(id: "blueTang", name: "Blue Tang", rule: .firstGlass, bodyHex: 0x2F7BEA, finHex: 0xFFC83D, shape: 1),
        Species(id: "clownFish", name: "Clown Fish", rule: .beforeHour(9), bodyHex: 0xFF8A3D, finHex: 0xFFFFFF, shape: 1),
        Species(id: "goldenKoi", name: "Golden Koi", rule: .goalDays(1), bodyHex: 0xFFB020, finHex: 0xFF6A3D, shape: 2),
        Species(id: "mintWrasse", name: "Mint Wrasse", rule: .challengePrize("Swap one soda"), bodyHex: 0x3FD6A4, finHex: 0x1A8F6B, shape: 0),
        Species(id: "coralPuff", name: "Coral Puff", rule: .goalDays(5), bodyHex: 0xFF7A8C, finHex: 0xFFD1D8, shape: 1),
        Species(id: "nightTetra", name: "Night Tetra", rule: .challengePrize("Wind down"), bodyHex: 0x5B4BDB, finHex: 0x7FE7FF, shape: 0),
        Species(id: "moonJelly", name: "Moon Jelly", rule: .plusWelcome, bodyHex: 0xD9E6FF, finHex: 0xB7C8F5, shape: 1),
        Species(id: "seaGlass", name: "Sea Glass", rule: .goalDays(10), bodyHex: 0x8FE3E0, finHex: 0x4FB8C9, shape: 0),
        Species(id: "reefRay", name: "Reef Ray", rule: .goalDays(14), bodyHex: 0x6B88A8, finHex: 0x40566E, shape: 2),
        Species(id: "lanternFish", name: "Lantern Fish", rule: .goalStreak(3), bodyHex: 0x30436B, finHex: 0xFFE27A, shape: 0),
        Species(id: "seaTurtle", name: "Sea Turtle", rule: .goalDays(20), bodyHex: 0x5FA05A, finHex: 0x3C6E3A, shape: 1),
        Species(id: "amberGoby", name: "Amber Goby", rule: .goalStreak(7), bodyHex: 0xE0962E, finHex: 0x8C5418, shape: 2),
        Species(id: "duskSnapper", name: "Dusk Snapper", rule: .goalDays(30), bodyHex: 0xD9566B, finHex: 0x7A2E52, shape: 0),
        Species(id: "sandDarter", name: "Sand Darter", rule: .goalStreak(14), bodyHex: 0xD8C29A, finHex: 0x9C8358, shape: 2),
        Species(id: "kelpPipefish", name: "Kelp Pipefish", rule: .goalDays(60), bodyHex: 0x7E9E3A, finHex: 0x4F6A1E, shape: 2),
    ]

    public static let levels: [(goalDays: Int, name: String)] = [
        (0, "Shallows"), (3, "Tide pool"), (7, "Shoal"), (14, "Lagoon"),
        (30, "Open water"), (60, "Deep reef"), (100, "Abyss"),
    ]
}

/// What the reef engine needs from the ledger.
public struct ReefProgress: Sendable, Equatable {
    public var hasAnyEntry: Bool
    public var earliestHourEver: Int?
    public var goalDays: Int
    public var bestGoalStreak: Int
    public var hasPlus: Bool
    /// Species awarded by events (challenge prizes, pearls). Append-only, so awarding twice is a no-op.
    public var awardedIDs: Set<String>

    public init(hasAnyEntry: Bool, earliestHourEver: Int?, goalDays: Int, bestGoalStreak: Int, hasPlus: Bool = false,
                awardedIDs: Set<String> = []) {
        self.hasAnyEntry = hasAnyEntry
        self.earliestHourEver = earliestHourEver
        self.goalDays = goalDays
        self.bestGoalStreak = bestGoalStreak
        self.hasPlus = hasPlus
        self.awardedIDs = awardedIDs
    }
}

public struct ReefState: Sendable, Equatable {
    public let level: Int
    public let levelName: String
    public let corals: Int
    public let foundIDs: Set<String>
    /// Goal days still needed for the next level, nil at the top level.
    public let goalDaysToNextLevel: Int?
    public let nextVisitor: (species: Species, progress: Int, target: Int)?

    public static func == (a: ReefState, b: ReefState) -> Bool {
        a.level == b.level && a.corals == b.corals && a.foundIDs == b.foundIDs
            && a.goalDaysToNextLevel == b.goalDaysToNextLevel && a.nextVisitor?.species.id == b.nextVisitor?.species.id
    }
}

/// Decides what the reef holds. The app draws it.
public enum ReefEngine {
    /// One fish per entry of at least 100 ml counted. On day one, fish wait until 25% of the goal.
    public static func fishToday(_ entries: [DrinkEntry], goalML: Int, isFirstDay: Bool) -> Int {
        let counted = entries.reduce(0) { $0 + $1.countedML }
        if isFirstDay, counted * 100 < goalML * SipConfig.firstFishPercent.value { return 0 }
        return entries.filter { $0.countedML >= SipConfig.fishMinCountedML.value }.count
    }

    public static func isFound(_ rule: UnlockRule, _ p: ReefProgress) -> Bool {
        switch rule {
        case .firstGlass: p.hasAnyEntry
        case .beforeHour(let h): (p.earliestHourEver ?? 99) < h
        case .goalDays(let n): p.goalDays >= n
        case .goalStreak(let n): p.bestGoalStreak >= n
        case .challengePrize: false
        case .plusWelcome: p.hasPlus
        }
    }

    public static func state(_ p: ReefProgress) -> ReefState {
        let levels = ReefCatalog.levels
        let index = levels.lastIndex { p.goalDays >= $0.goalDays } ?? 0
        let found = Set(ReefCatalog.species.filter { isFound($0.rule, p) || p.awardedIDs.contains($0.id) }.map(\.id))
        let nextLevel = index + 1 < levels.count ? levels[index + 1].goalDays - p.goalDays : nil

        let candidates: [(Species, Int, Int)] = ReefCatalog.species.compactMap { s in
            guard !found.contains(s.id) else { return nil }
            switch s.rule {
            case .goalDays(let n): return (s, p.goalDays, n)
            case .goalStreak(let n): return (s, p.bestGoalStreak, n)
            default: return nil
            }
        }
        let next = candidates.min { ($0.2 - $0.1) < ($1.2 - $1.1) }
        return ReefState(level: index + 1, levelName: levels[index].name,
                         corals: 1 + p.goalDays / SipConfig.coralGoalDaysPerColony.value,
                         foundIDs: found, goalDaysToNextLevel: nextLevel,
                         nextVisitor: next.map { (species: $0.0, progress: $0.1, target: $0.2) })
    }
}
