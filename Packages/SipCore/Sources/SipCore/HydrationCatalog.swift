import Foundation

/// Drink kinds with the default share that counts as water (screen 71, C-04).
public enum DrinkKind: String, CaseIterable, Sendable, Codable, Identifiable {
    case water, sparkling, coconutWater, tea, coffee, milk, juice, softDrink, alcohol

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .water: "Water"
        case .sparkling: "Sparkling"
        case .coconutWater: "Coconut water"
        case .tea: "Tea"
        case .coffee: "Coffee"
        case .milk: "Milk"
        case .juice: "Juice"
        case .softDrink: "Soft drink"
        case .alcohol: "Alcohol"
        }
    }

    /// Percent of the volume that counts toward the goal.
    public var defaultFactorPercent: Int {
        switch self {
        case .water, .sparkling, .coconutWater: 100
        case .tea, .milk, .juice: 90
        case .coffee, .softDrink: 80
        case .alcohol: 0
        }
    }

    public var symbolName: String {
        switch self {
        case .water: "drop.fill"
        case .sparkling: "bubbles.and.sparkles.fill"
        case .coconutWater: "leaf.fill"
        case .tea: "cup.and.saucer.fill"
        case .coffee: "mug.fill"
        case .milk: "waterbottle.fill"
        case .juice: "takeoutbag.and.cup.and.straw.fill"
        case .softDrink: "bubbles.and.sparkles"
        case .alcohol: "wineglass.fill"
        }
    }

    /// Typical serving for a new preset `[assumed]`.
    public var defaultSizeML: Int {
        switch self {
        case .water: 250
        case .sparkling, .softDrink: 330
        case .coconutWater: 330
        case .tea: 240
        case .coffee: 180
        case .milk: 250
        case .juice: 200
        case .alcohol: 150
        }
    }

    public var colorHex: UInt32 {
        switch self {
        case .water: 0x3B9BFF
        case .sparkling: 0x7FC8FF
        case .coconutWater: 0x9BD7A8
        case .tea: 0xC98B4A
        case .coffee: 0x7A4E2D
        case .milk: 0xE8E2D6
        case .juice: 0xFFA940
        case .softDrink: 0xFF5A6E
        case .alcohol: 0x9C6ADE
        }
    }

    /// Groups for "Today's mix" (57).
    public var mixGroup: String {
        switch self {
        case .water, .sparkling, .coconutWater: "Water"
        case .tea, .coffee: "Tea and coffee"
        case .milk, .juice: "Milk and juice"
        case .softDrink, .alcohol: "Other"
        }
    }
}

public enum HydrationCatalog {
    /// `round(volume x factor)`, halves away from zero, in integer maths.
    public static func counted(volumeML: Int, factorPercent: Int) -> Int {
        let volume = max(0, volumeML)
        let percent = min(max(factorPercent, 0), 100)
        return (volume * percent * 2 + 100) / 200
    }

    public static func counted(volumeML: Int, kind: DrinkKind) -> Int {
        counted(volumeML: volumeML, factorPercent: kind.defaultFactorPercent)
    }
}
