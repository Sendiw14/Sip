import Foundation

/// Free and Plus as data (section 4.5). Changing a row is a one-line edit.
public enum Capability: String, Sendable, CaseIterable {
    case logging, reminders, coralReef, reefdex, duoOnePartner, insightsWeekMonth, siri, controls
    case thirstForecast, runMode, plusThemes, circleOfFive, yearExtras
    case widgets, watchApp
}

public enum Entitlements {
    /// D-03 default follows Figma: widgets and the Watch app are Plus.
    public static let plusOnly: Set<Capability> = [
        .thirstForecast, .runMode, .plusThemes, .circleOfFive, .yearExtras, .widgets, .watchApp,
    ]

    public static func allows(_ capability: Capability, hasPlus: Bool) -> Bool {
        hasPlus || !plusOnly.contains(capability)
    }

    /// Duo circle size (D-09).
    public static func circleLimit(hasPlus: Bool) -> Int { hasPlus ? 5 : 1 }

    public static func themeAllowed(_ theme: ReefTheme, hasPlus: Bool) -> Bool {
        theme == .coral || allows(.plusThemes, hasPlus: hasPlus)
    }
}

/// What Sip touches, generated into Privacy at a glance (72), the Health sheet (73) and the privacy labels (15.1).
public enum PrivacyInventory {
    public struct Fact: Sendable, Identifiable, Equatable {
        public var id: String { title }
        public let title: String
        public let detail: String
        public let symbol: String
    }

    public static let healthWrites = ["Water"]
    public static let healthReads = ["Workouts", "Body weight"]
    public static let healthReadsOptIn = ["Sleep"]

    public static func healthTypes(sleepOn: Bool) -> [(name: String, access: String)] {
        [("Water", "Read and write"), ("Workouts", "Read"), ("Body weight", "Read")]
            + (sleepOn ? [("Sleep", "Read")] : [])
    }

    public static func facts(iCloudSync: Bool, shareWithDuo: Bool) -> [Fact] {
        [
            Fact(title: "Lives on your iPhone", detail: iCloudSync ? "And in your private iCloud, which only you can read." : "Nothing leaves this phone. iCloud sync is off.", symbol: "iphone"),
            Fact(title: "Apple Health", detail: "Writes \(healthWrites.joined(separator: ", ").lowercased()). Reads \(healthReads.joined(separator: " and ").lowercased()) to set your goal. Never heart rate.", symbol: "heart.fill"),
            Fact(title: "Your duo sees two numbers", detail: shareWithDuo ? "Your daily percent and your streak. Never what you drink." : "Nothing. Sharing with your duo is off.", symbol: "person.2.fill"),
            Fact(title: "Camera", detail: "Frames stay in memory and are never saved or sent.", symbol: "camera.fill"),
            Fact(title: "Location", detail: "Approximate, only while you use Sip, for hot-day goals. No history kept.", symbol: "location.fill"),
            Fact(title: "No ads, no tracking", detail: "No third-party analytics or advertising SDKs.", symbol: "hand.raised.fill"),
        ]
    }
}
