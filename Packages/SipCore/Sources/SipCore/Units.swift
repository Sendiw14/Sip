import Foundation

/// Volume display unit (37). Storage is always millilitres.
public enum VolumeUnit: String, Codable, Sendable, CaseIterable, Identifiable {
    case ml, oz, cups
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .ml: "Millilitres"
        case .oz: "Ounces"
        case .cups: "Cups"
        }
    }
    public static let mlPerOz = 29.5735
    public static let mlPerCup = Constant(237.0, .figma)
}

/// How progress reads on Today and widgets (37).
public enum ProgressStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case amount, percent, glassesLeft
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .amount: "Amount"
        case .percent: "Percent"
        case .glassesLeft: "Glasses left"
        }
    }
}

/// Formats every volume on every surface (4.4): today in ml, weekly and longer in litres, both in the user's unit.
public enum Units {
    /// "1,450 ml", "49 oz", "6.1 cups".
    public static func amount(_ ml: Int, _ unit: VolumeUnit) -> String {
        "\(number(ml, unit)) \(suffix(unit))"
    }

    /// The bare number for big displays, with `suffix` shown beside it.
    public static func number(_ ml: Int, _ unit: VolumeUnit) -> String {
        switch unit {
        case .ml: return ml.formatted()
        case .oz: return Int((Double(ml) / VolumeUnit.mlPerOz).rounded()).formatted()
        case .cups: return (Double(ml) / VolumeUnit.mlPerCup.value).formatted(.number.precision(.fractionLength(1)))
        }
    }

    public static func suffix(_ unit: VolumeUnit) -> String {
        switch unit {
        case .ml: "ml"
        case .oz: "oz"
        case .cups: "cups"
        }
    }

    /// For VoiceOver: "1,450 millilitres", "49 ounces", "6.1 cups".
    public static func spoken(_ ml: Int, _ unit: VolumeUnit) -> String {
        let word = switch unit {
        case .ml: "millilitres"
        case .oz: "ounces"
        case .cups: "cups"
        }
        return "\(number(ml, unit)) \(word)"
    }

    /// Weekly and longer figures: "2.4 L", "81 oz", "10.1 cups".
    public static func long(_ ml: Int, _ unit: VolumeUnit) -> String {
        switch unit {
        case .ml: "\((Double(ml) / 1_000).formatted(.number.precision(.fractionLength(1)))) L"
        default: amount(ml, unit)
        }
    }

    /// A year's total as a big number and its word (Your year and the share card, 4.4): "69 litres" from 10 litres up,
    /// as S0406 draws it, else "4.2 L", "2,333 oz", "292.3 cups".
    public static func yearTotal(_ ml: Int, _ unit: VolumeUnit) -> (number: String, word: String) {
        if unit == .ml, ml >= 10_000 { return (Int((Double(ml) / 1_000).rounded()).formatted(), "litres") }
        return unit == .ml ? ((Double(ml) / 1_000).formatted(.number.precision(.fractionLength(1))), "L") : (number(ml, unit), suffix(unit))
    }

    /// Converts a value typed in the user's unit back to millilitres.
    public static func toML(_ value: Double, _ unit: VolumeUnit) -> Int {
        switch unit {
        case .ml: Int(value.rounded())
        case .oz: Int((value * VolumeUnit.mlPerOz).rounded())
        case .cups: Int((value * VolumeUnit.mlPerCup.value).rounded())
        }
    }
}

/// CSV export (39) with formula-injection neutralised (S-05).
public enum CSVExport {
    public static func escape(_ field: String) -> String {
        var value = field
        if let first = value.first, ["=", "+", "-", "@", "\t", "\r"].contains(first) { value = "'" + value }
        if value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            value = "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    public static func entries(_ entries: [DrinkEntry]) -> String {
        let formatter = ISO8601DateFormatter()
        var lines = ["id,logged_at,time_zone,day,drink,volume_ml,counts_percent,counted_ml,source,note"]
        for e in entries.sorted(by: { $0.loggedAt < $1.loggedAt }) {
            lines.append([e.id.uuidString, formatter.string(from: e.loggedAt), e.tzID, e.dayKey, e.kind.displayName,
                          String(e.volumeML), String(e.factorPercent), String(e.countedML), e.source.rawValue, e.note ?? ""]
                .map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func checkIns(_ checkIns: [EnergyCheckIn]) -> String {
        (["day,energy_level,counted_by_2pm_ml"] + checkIns.map { [$0.dayKey, EnergyEngine.levels[max(0, min(4, $0.level - 1))], String($0.countedBy2PM)].map(escape).joined(separator: ",") })
            .joined(separator: "\n") + "\n"
    }
}
