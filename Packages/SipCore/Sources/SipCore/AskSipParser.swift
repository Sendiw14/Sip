import Foundation

/// Deterministic parser for Ask Sip (D-11). The on-device model path uses the same output type
/// and falls back to this when Apple Intelligence is unavailable.
public enum AskSipParser {
    public struct Item: Sendable, Equatable, Hashable {
        public let kind: DrinkKind
        public let volumeML: Int
        public init(kind: DrinkKind, volumeML: Int) {
            self.kind = kind
            self.volumeML = volumeML
        }
        public var countedML: Int { HydrationCatalog.counted(volumeML: volumeML, kind: kind) }
    }

    public enum Command: Sendable, Equatable {
        case log([Item])
        case undoLast
        case whyGoal
        case planDay
        case total
        case unknown
    }

    static let numbers: [String: Int] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
        "seven": 7, "eight": 8, "nine": 9, "ten": 10, "couple": 2, "few": 3, "half": 0, "another": 1,
    ]

    /// Longest keys first so "sparkling water" wins over "water".
    static let kinds: [(String, DrinkKind)] = [
        ("sparkling water", .sparkling), ("coconut water", .coconutWater), ("soft drink", .softDrink),
        ("iced tea", .tea), ("green tea", .tea), ("seltzer", .sparkling), ("sparkling", .sparkling), ("fizzy", .sparkling),
        ("coconut", .coconutWater), ("espresso", .coffee), ("latte", .coffee), ("cappuccino", .coffee),
        ("coffee", .coffee), ("tea", .tea), ("matcha", .tea), ("milk", .milk), ("smoothie", .juice), ("juice", .juice),
        ("soda", .softDrink), ("cola", .softDrink), ("lemonade", .softDrink), ("coke", .softDrink),
        ("beer", .alcohol), ("wine", .alcohol), ("cocktail", .alcohol), ("water", .water),
    ]

    /// Container sizes `[assumed]`.
    static let containers: [(String, Int)] = [
        ("large bottle", 750), ("big bottle", 750), ("small bottle", 330), ("pint", 470), ("bottle", 500),
        ("glass", 250), ("cup", 240), ("mug", 300), ("can", 330), ("shot", 30), ("sip", 50), ("jug", 1_000),
    ]

    public static func parse(_ text: String) -> Command {
        let lower = text.lowercased().replacingOccurrences(of: "’", with: "'")
        if lower.contains("undo") || lower.contains("remove the last") || lower.contains("delete the last") { return .undoLast }
        if lower.contains("why") && lower.contains("goal") { return .whyGoal }
        if lower.contains("plan my day") || lower.contains("plan the day") { return .planDay }
        if lower.contains("how much") || lower.contains("total") || lower.contains("so far") { return .total }

        let separators = [" and then ", " and ", ", ", " plus ", " then ", " with ", "&", ";"]
        var parts = [lower]
        for sep in separators { parts = parts.flatMap { $0.components(separatedBy: sep) } }
        var items: [Item] = []
        var lastKind: DrinkKind?
        for part in parts.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }) where !part.isEmpty {
            if let item = parseSegment(part, inheritedKind: lastKind) {
                items.append(contentsOf: Array(repeating: Item(kind: item.kind, volumeML: item.volume), count: item.count))
                lastKind = item.kind
            }
        }
        return items.isEmpty ? .unknown : .log(items)
    }

    static func parseSegment(_ s: String, inheritedKind: DrinkKind?) -> (kind: DrinkKind, volume: Int, count: Int)? {
        let kind = kinds.first { s.contains($0.0) }?.1
        let container = containers.first { s.range(of: "\\b\($0.0)", options: .regularExpression) != nil }
        let volume = explicitVolume(s)
        guard kind != nil || container != nil || volume != nil else { return nil }
        let resolvedKind = kind ?? inheritedKind ?? .water
        var count = 1
        let words = s.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "." }).map(String.init)
        if let first = words.first {
            if let n = numbers[first] { count = n }
            else if volume == nil, let n = Int(first), n > 0, n <= 12 { count = n }
        }
        if s.contains("half") { count = 1 }
        let size = volume ?? container.map { s.contains("half") ? $0.1 / 2 : $0.1 } ?? resolvedKind.defaultSizeML
        guard size > 0, size <= 2_000, count > 0 else { return nil }
        return (resolvedKind, size, count)
    }

    /// "500 ml", "500ml", "1.5 l", "1 litre", "12 oz".
    static func explicitVolume(_ s: String) -> Int? {
        let pattern = #"(\d+(?:\.\d+)?)\s*(ml|millilit(?:re|er)s?|l\b|lit(?:re|er)s?|oz|ounces?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let numberRange = Range(match.range(at: 1), in: s), let unitRange = Range(match.range(at: 2), in: s),
              let value = Double(s[numberRange]) else { return nil }
        let unit = s[unitRange]
        if unit.hasPrefix("m") { return Int(value.rounded()) }
        if unit.hasPrefix("o") { return Int((value * 29.5735).rounded()) }
        return Int((value * 1_000).rounded())
    }
}
