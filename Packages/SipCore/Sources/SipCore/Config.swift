import Foundation

/// Where a constant came from. `.sample` and `.assumed` values need review before release (D-02).
public enum Review: String, Sendable {
    case figma, derived, assumed, sample
}

/// A typed constant with its provenance marker.
public struct Constant<Value: Sendable>: Sendable {
    public let value: Value
    public let review: Review
    public init(_ value: Value, _ review: Review) {
        self.value = value
        self.review = review
    }
}

/// Every goal, streak and reef constant in one place (section 8).
public enum SipConfig {
    public static let bodyMLPerKg = Constant(35, .figma)
    public static let activeAdderML = Constant(300, .figma)
    public static let lightAdderML = Constant(0, .sample)
    public static let athleteAdderML = Constant(500, .sample)
    public static let mildAdderML = Constant(0, .sample)
    public static let warmAdderML = Constant(0, .figma)
    public static let hotAdderML = Constant(200, .sample)
    public static let hotDayBaseC = Constant(28.0, .derived)
    public static let hotDayCapML = Constant(400, .figma)
    public static let goalFloorML = Constant(1_200, .sample)
    public static let goalCeilingML = Constant(5_000, .sample)

    public static let streakThresholdPercent = Constant(80, .figma)
    public static let goalThresholdPercent = Constant(100, .figma)

    public static let fishMinCountedML = Constant(100, .assumed)
    public static let fishDrawCap = Constant(12, .assumed)
    public static let firstFishPercent = Constant(25, .figma)
    public static let coralGoalDaysPerColony = Constant(5, .assumed)

    public static let defaultGlassML = Constant(250, .figma)
    public static let wakeUpGlassML = Constant(300, .figma)
    public static let quickAddSizes = Constant([250, 500], .figma)
    public static let sheetSizes = Constant([150, 250, 330, 500], .figma)
    public static let minDaysForInsights = Constant(3, .assumed)
    public static let minDaysForDip = Constant(7, .assumed)
}
