import Foundation

/// Weather as the engines need it. Providers live in the app (fixture or WeatherKit).
public struct WeatherSnapshot: Sendable, Equatable, Codable {
    public var maxTempC: Double
    /// Hourly temperatures keyed by local hour 0...23.
    public var hourlyC: [Int: Double]
    public var humid: Bool
    public var condition: String

    public init(maxTempC: Double, hourlyC: [Int: Double] = [:], humid: Bool = false, condition: String = "Sunny") {
        self.maxTempC = maxTempC
        self.hourlyC = hourlyC
        self.humid = humid
        self.condition = condition
    }

    /// A smooth day curve peaking at 3 PM, for fixtures and when only a maximum is known.
    public static func curve(max: Double, min: Double? = nil, humid: Bool = false) -> WeatherSnapshot {
        let low = min ?? max - 9
        var hours: [Int: Double] = [:]
        for h in 0..<24 {
            let phase = cos(Double(h - 15) / 24 * 2 * .pi)
            hours[h] = ((low + (max - low) * (phase + 1) / 2) * 10).rounded() / 10
        }
        return WeatherSnapshot(maxTempC: max, hourlyC: hours, humid: humid, condition: max >= 30 ? "Hot and sunny" : "Mild")
    }

    public var peakHour: Int { hourlyC.max { $0.value < $1.value }?.key ?? 15 }
}

/// Thirst forecast (section 8.8). Only the heat term changes the goal; other rows are information.
public enum ForecastEngine {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String { title }
        public let title: String
        public let detail: String
        public let deltaML: Int?
    }

    public struct Forecast: Sendable, Equatable {
        public let goalML: Int
        public let deltaML: Int
        /// Share of the day's need per waking hour, summing to `goalML`.
        public let hourlyML: [(hour: Int, ml: Int)]
        public let rows: [Row]
        public let peakHour: Int
        public let peakTempC: Double

        public static func == (a: Forecast, b: Forecast) -> Bool {
            a.goalML == b.goalML && a.deltaML == b.deltaML && a.rows == b.rows && a.peakHour == b.peakHour
        }
    }

    /// `input.hotDayExtraOn` off means no heat term. `coffeePercent` is what the person's coffee counts at.
    public static func forecast(input: GoalInput, weather: WeatherSnapshot, wakeHour: Int = 7, bedHour: Int = 23,
                                coffeesToday: Int = 0, coffeePercent: Int = DrinkKind.coffee.defaultFactorPercent,
                                runAt: Date? = nil, unit: VolumeUnit = .ml) -> Forecast {
        var base = input
        base.forecastMaxC = nil
        let baseGoal = GoalEngine.goal(base).goalML
        var withHeat = input
        withHeat.forecastMaxC = weather.maxTempC
        let result = GoalEngine.goal(withHeat)
        let delta = result.goalML - baseGoal

        var rows: [Row] = []
        if delta > 0 {
            rows.append(Row(title: "Heat", detail: "\(Int(weather.maxTempC.rounded()))° at peak", deltaML: delta))
        }
        if let runAt {
            let time = runAt.formatted(date: .omitted, time: .shortened)
            rows.append(Row(title: "Run at \(time)", detail: "Top up \(Units.amount(PreRunPlan.targetML.value, unit)) before", deltaML: nil))
        }
        if coffeesToday > 0 {
            rows.append(Row(title: "\(coffeesToday) coffee\(coffeesToday == 1 ? "" : "s")", detail: "Counted at \(coffeePercent)%", deltaML: nil))
        }

        let hours = Array(wakeHour..<max(wakeHour + 1, bedHour))
        let weights = hours.map { h in 1 + max(0, (weather.hourlyC[h] ?? weather.maxTempC) - 20) / 10 }
        let total = weights.reduce(0, +)
        var hourly = zip(hours, weights).map { ($0, Int((Double(result.goalML) * $1 / total).rounded())) }
        // Put rounding drift on the peak hour so the curve sums exactly to the headline.
        let drift = result.goalML - hourly.reduce(0) { $0 + $1.1 }
        if let i = hourly.firstIndex(where: { $0.0 == weather.peakHour }) ?? hourly.indices.last { hourly[i].1 += drift }

        return Forecast(goalML: result.goalML, deltaML: delta, hourlyML: hourly.map { (hour: $0.0, ml: $0.1) },
                        rows: rows, peakHour: weather.peakHour, peakTempC: weather.hourlyC[weather.peakHour] ?? weather.maxTempC)
    }
}

/// Sweat estimate for Run mode (section 8.9). Always labelled an estimate; heart rate is never read.
public enum RunEstimator {
    public static func sweatRateMLPerHour(tempC: Double, humid: Bool) -> Int {
        let raw = 600 + 40 * max(0, tempC - 20) + (humid ? 100 : 0)
        return Int(min(max(raw, 400), 1_500).rounded())
    }

    public static func lossML(tempC: Double, humid: Bool, seconds: TimeInterval) -> Int {
        Int((Double(sweatRateMLPerHour(tempC: tempC, humid: humid)) * seconds / 3_600).rounded())
    }

    public static func recoveryML(lossML: Int) -> Int { GoalEngine.round50(Int((1.15 * Double(lossML)).rounded())) }

    /// Whole 5 km marks passed between two distances, for the wrist tap.
    public static func marksCrossed(from: Double, to: Double) -> Int { Int(to / 5_000) - Int(from / 5_000) }
}

/// Afternoon energy pattern (section 8.10). Hedged, never causal.
public enum EnergyEngine {
    public static let levels = ["Drained", "Low", "Okay", "Good", "Sharp"]
    public static let minCheckIns = Constant(14, .assumed)
    public static let minPerGroup = Constant(5, .assumed)
    public static let splitML = Constant(1_500, .figma)
    public static let minDifference = Constant(0.5, .assumed)

    /// The "What Sip noticed" line, or nil when there is not enough data or no clear difference.
    /// `split` is `splitML` in the person's unit.
    public static func noticed(_ checkIns: [EnergyCheckIn], split: String = "1.5 L") -> String? {
        guard checkIns.count >= minCheckIns.value else { return nil }
        let high = checkIns.filter { $0.countedBy2PM >= splitML.value }.map(\.level)
        let low = checkIns.filter { $0.countedBy2PM < splitML.value }.map(\.level)
        guard high.count >= minPerGroup.value, low.count >= minPerGroup.value else { return nil }
        let diff = Double(high.reduce(0, +)) / Double(high.count) - Double(low.reduce(0, +)) / Double(low.count)
        guard abs(diff) >= minDifference.value else { return nil }
        return diff > 0
            ? "On days you reach \(split) by 2 PM, you rate your afternoon energy higher."
            : "On days you reach \(split) by 2 PM, you rate your afternoon energy lower."
    }
}
