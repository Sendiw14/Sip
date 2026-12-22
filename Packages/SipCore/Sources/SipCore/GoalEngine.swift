import Foundation

public enum Activity: String, CaseIterable, Sendable, Codable {
    case light, active, athlete
    public var displayName: String {
        switch self {
        case .light: "Light"
        case .active: "Active"
        case .athlete: "Athlete"
        }
    }
    var adderML: Int {
        switch self {
        case .light: SipConfig.lightAdderML.value
        case .active: SipConfig.activeAdderML.value
        case .athlete: SipConfig.athleteAdderML.value
        }
    }
}

public enum Climate: String, CaseIterable, Sendable, Codable {
    case mild, warm, hot
    public var displayName: String {
        switch self {
        case .mild: "Mild"
        case .warm: "Warm"
        case .hot: "Hot"
        }
    }
    var adderML: Int {
        switch self {
        case .mild: SipConfig.mildAdderML.value
        case .warm: SipConfig.warmAdderML.value
        case .hot: SipConfig.hotAdderML.value
        }
    }
}

public struct GoalInput: Sendable, Equatable {
    public var weightKg: Double
    public var activity: Activity
    public var climate: Climate
    public var forecastMaxC: Double?
    public var hotDayExtraOn: Bool
    public var customGoalML: Int?
    public var doctorLimitML: Int?

    public init(weightKg: Double, activity: Activity, climate: Climate, forecastMaxC: Double? = nil,
                hotDayExtraOn: Bool = true, customGoalML: Int? = nil, doctorLimitML: Int? = nil) {
        self.weightKg = weightKg
        self.activity = activity
        self.climate = climate
        self.forecastMaxC = forecastMaxC
        self.hotDayExtraOn = hotDayExtraOn
        self.customGoalML = customGoalML
        self.doctorLimitML = doctorLimitML
    }
}

public struct GoalResult: Sendable, Equatable {
    public enum Source: Sendable, Equatable { case computed, custom, doctor }
    public let goalML: Int
    public let source: Source
    public let hotDayML: Int
    /// Ordered explanation lines for screen 70.
    public let lines: [String]
}

/// Explainable daily goal (section 8.1).
public enum GoalEngine {
    public static func round50(_ value: Int) -> Int {
        Int((Double(value) / 50).rounded(.toNearestOrAwayFromZero)) * 50
    }

    public static func hotDayExtra(maxTempC: Double) -> Int {
        let raw = round50(Int((100 * (maxTempC - SipConfig.hotDayBaseC.value)).rounded()))
        return min(max(raw, 0), SipConfig.hotDayCapML.value)
    }

    /// `unit` is only for the words in `lines`; the goal itself is always millilitres.
    public static func goal(_ input: GoalInput, unit: VolumeUnit = .ml) -> GoalResult {
        func ml(_ value: Int) -> String { Units.amount(value, unit) }
        let floor = SipConfig.goalFloorML.value, ceiling = SipConfig.goalCeilingML.value
        if let doctor = input.doctorLimitML {
            return GoalResult(goalML: doctor, source: .doctor, hotDayML: 0,
                              lines: ["Set by your doctor: \(ml(doctor)) a day"])
        }
        if let custom = input.customGoalML {
            let value = min(max(custom, floor), ceiling)
            return GoalResult(goalML: value, source: .custom, hotDayML: 0,
                              lines: ["Set by you: \(ml(value)) a day"])
        }
        let kg = min(max(input.weightKg, 30), 200)
        let body = Int((kg * Double(SipConfig.bodyMLPerKg.value)).rounded())
        let hot = (input.hotDayExtraOn ? input.forecastMaxC.map(hotDayExtra(maxTempC:)) : nil) ?? 0
        func goalML(_ extra: Int) -> Int { min(max(round50(body + input.activity.adderML + input.climate.adderML + extra), floor), ceiling) }
        let total = goalML(hot)
        // What the heat really added: at the floor and the ceiling that is less than the forecast's extra.
        let added = total - goalML(0)

        // The rate stays in ml: 35 ml a kilogram rounds to "1 oz" and the sum would read wrong.
        var lines = ["Body, \(Int(kg)) kg x \(SipConfig.bodyMLPerKg.value) ml = \(ml(body))"]
        let activityAdder = input.activity.adderML
        lines.append(activityAdder == 0
                     ? "Activity, \(input.activity.displayName): no extra"
                     : "Activity, \(input.activity.displayName): +\(ml(activityAdder))")
        let climateAdder = input.climate.adderML
        lines.append(climateAdder == 0
                     ? "\(input.climate.displayName) place: Included"
                     : "\(input.climate.displayName) place: +\(ml(climateAdder))")
        if added > 0 {
            lines.append("Hot day extra: +\(ml(added)) today")
        } else {
            lines.append("Hot day extra: only on hot days, up to \(ml(SipConfig.hotDayCapML.value))")
        }
        lines.append("\(ml(total)) a day, rounded")
        return GoalResult(goalML: total, source: .computed, hotDayML: added, lines: lines)
    }
}
