import Foundation

// Pure geometry and lighting for the Sip 2.0 scene engine (upgrade prompt 6.1, 6.3, 6.4).
// No SwiftUI here so every rule is unit tested without a view.

// MARK: - Colour

/// An sRGB colour with alpha, 0 to 1 per channel.
public struct RGBA: Equatable, Sendable {
    public var r, g, b, a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    public init(hex: UInt32, alpha: Double = 1) {
        self.init(r: Double((hex >> 16) & 0xFF) / 255, g: Double((hex >> 8) & 0xFF) / 255, b: Double(hex & 0xFF) / 255, a: alpha)
    }

    public func opacity(_ alpha: Double) -> RGBA { RGBA(r: r, g: g, b: b, a: alpha) }

    /// Straight linear blend; every channel stays between the two ends.
    public static func lerp(_ x: RGBA, _ y: RGBA, _ t: Double) -> RGBA {
        let t = min(max(t, 0), 1)
        return RGBA(r: x.r + (y.r - x.r) * t, g: x.g + (y.g - x.g) * t, b: x.b + (y.b - x.b) * t, a: x.a + (y.a - x.a) * t)
    }

    /// WCAG relative luminance.
    public var luminance: Double {
        func ch(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
    }

    /// WCAG contrast ratio of two opaque colours.
    public static func contrast(_ x: RGBA, _ y: RGBA) -> Double {
        let (hi, lo) = (max(x.luminance, y.luminance), min(x.luminance, y.luminance))
        return (hi + 0.05) / (lo + 0.05)
    }

    /// This colour drawn over an opaque background.
    public func over(_ background: RGBA) -> RGBA {
        RGBA(r: r * a + background.r * (1 - a), g: g * a + background.g * (1 - a), b: b * a + background.b * (1 - a))
    }
}

// MARK: - Layout

/// Where the waterline and the hero sit on Today (6.3). Points from the top of the screen.
public struct SceneLayout: Equatable, Sendable {
    public let goalLineY: Double
    public let emptyLineY: Double
    /// The bottom of the date line; the hero never rises closer than 12 pt to it.
    public let dateLineBottom: Double

    /// The minimum pool: a new day still shows 40 pt of water.
    public static let minimumPool = 40.0
    /// Hero offsets above the waterline `[Figma2]`.
    public static let numberAbove = 102.0, labelAbove = 129.0, chipAbove = 134.0, shadowBelow = 2.0
    public static let numberHeight = 104.0

    /// The 402 by 874 reference frame: goal line 170, empty line 700, date line ending at 124.
    public static let reference = SceneLayout(goalLineY: 170, emptyLineY: 700, dateLineBottom: 124)

    public init(goalLineY: Double, emptyLineY: Double, dateLineBottom: Double) {
        self.goalLineY = goalLineY
        self.emptyLineY = emptyLineY
        self.dateLineBottom = dateLineBottom
    }

    /// Other screens `[derived]`: the goal line 46 pt below the date line, the empty line 90 pt above the tab bar.
    public init(dateLineBottom: Double, tabBarTop: Double) {
        self.init(goalLineY: dateLineBottom + 46, emptyLineY: tabBarTop - 90, dateLineBottom: dateLineBottom)
    }

    /// y(p) = min(empty - 40, empty - (empty - goal) * p), p clamped to 0...1. At the goal and above, the goal line.
    public func waterline(progress: Double) -> Double {
        let p = min(max(progress, 0), 1)
        return min(emptyLineY - Self.minimumPool, emptyLineY - (emptyLineY - goalLineY) * p)
    }

    public struct Hero: Equatable, Sendable {
        public let waterline: Double
        public let numberTop: Double
        public let labelTop: Double
        public let chipTop: Double
        /// True once the label reached its limit under the date line and the water keeps rising over it.
        public let pinned: Bool
        /// True when the water covers the middle of the number: number, unit and label turn white.
        public let onWater: Bool
        /// 1 while the number sits on the water, fading to 0 as the water reaches its middle.
        public let shadowOpacity: Double
    }

    /// The pinning rule `[derived]` (ND-01).
    public func hero(progress: Double) -> Hero {
        let w = waterline(progress: progress)
        let limit = dateLineBottom + 12
        let shift = max(0, limit - (w - Self.labelAbove))
        let numberTop = w - Self.numberAbove + shift
        let middle = numberTop + Self.numberHeight / 2
        let bottom = w + shift - Self.numberAbove + Self.numberHeight
        let shadow = shift == 0 ? 1 : min(max((w - middle) / (bottom - middle), 0), 1)
        return Hero(waterline: w, numberTop: numberTop, labelTop: w - Self.labelAbove + shift, chipTop: w - Self.chipAbove + shift,
                    pinned: shift > 0, onWater: w < middle, shadowOpacity: shadow)
    }
}

// MARK: - Lighting

/// Every colour and strength of the scene for one moment (6.4). Interpolates channel by channel.
public struct SceneLighting: Equatable, Sendable {
    /// Sky sampled at `SceneLighting.skyStops`.
    public var sky: [RGBA]
    public var glow: RGBA
    public var starOpacity: Double
    public var cloudOpacity: Double
    public var moonOpacity: Double
    public var shaftStrength: Double
    /// Dark wash over the water at night.
    public var nightWash: Double
    /// 0 for dark chrome on a light sky, 1 for white chrome (night).
    public var chromeOnDark: Double
    /// The under-water gradient on Reef, sampled at `SceneLighting.reefStops`.
    public var reef: [RGBA]
    /// Heat shimmer on hot days, 0 or 1 at the ends.
    public var heat: Double

    public static let skyStops = [0.0, 0.28, 0.45, 1.0]

    /// The sky colour at a fraction of the screen height, from the four stops.
    public func sky(atFraction y: Double) -> RGBA {
        let stops = Self.skyStops
        guard let i = stops.indices.dropFirst().first(where: { stops[$0] >= y }) else { return sky.last ?? RGBA(hex: 0xFFFFFF) }
        let t = (y - stops[i - 1]) / max(stops[i] - stops[i - 1], 1e-9)
        return .lerp(sky[i - 1], sky[i], t)
    }

    /// True when white text reads better than ink on the sky at that height (U-08: measured, not assumed).
    /// Twilight's horizon is dark enough mid-screen that ink fails there.
    public func prefersWhiteText(atFraction y: Double) -> Bool {
        let bg = sky(atFraction: y)
        return RGBA.contrast(RGBA(hex: 0xFFFFFF), bg) > RGBA.contrast(RGBA(hex: 0x0B1220), bg)
    }

    /// The better of white and ink on the sky at that height; under 4.5 small text needs a ground of its own.
    public func bestTextContrast(atFraction y: Double) -> Double {
        let bg = sky(atFraction: y)
        return max(RGBA.contrast(RGBA(hex: 0xFFFFFF), bg), RGBA.contrast(RGBA(hex: 0x0B1220), bg))
    }
    public static let reefStops = [0.0, 0.35, 0.70, 1.0]

    public static func lerp(_ x: SceneLighting, _ y: SceneLighting, _ t: Double) -> SceneLighting {
        func n(_ a: Double, _ b: Double) -> Double { a + (b - a) * min(max(t, 0), 1) }
        return SceneLighting(sky: zip(x.sky, y.sky).map { RGBA.lerp($0, $1, t) }, glow: .lerp(x.glow, y.glow, t),
                             starOpacity: n(x.starOpacity, y.starOpacity), cloudOpacity: n(x.cloudOpacity, y.cloudOpacity),
                             moonOpacity: n(x.moonOpacity, y.moonOpacity), shaftStrength: n(x.shaftStrength, y.shaftStrength),
                             nightWash: n(x.nightWash, y.nightWash), chromeOnDark: n(x.chromeOnDark, y.chromeOnDark),
                             reef: zip(x.reef, y.reef).map { RGBA.lerp($0, $1, t) }, heat: n(x.heat, y.heat))
    }

    private static let reefDay = [RGBA(hex: 0x1F8FE8), RGBA(hex: 0x1669D2), RGBA(hex: 0x0E47AC), RGBA(hex: 0x082668)]
    private static let reefNight = [RGBA(hex: 0x0C1C66), RGBA(hex: 0x0A1652), RGBA(hex: 0x060D34), RGBA(hex: 0x03061C)]

    /// `[Figma2]` skyDay #BDE3FF to #FFF3E2 by 45 percent, warm glow, one cloud, full shafts.
    public static let day = SceneLighting(
        sky: [RGBA(hex: 0xBDE3FF), .lerp(RGBA(hex: 0xBDE3FF), RGBA(hex: 0xFFF3E2), 0.28 / 0.45), RGBA(hex: 0xFFF3E2), RGBA(hex: 0xFFF3E2)],
        glow: RGBA(hex: 0xFFD99A, alpha: 0.95), starOpacity: 0, cloudOpacity: 1, moonOpacity: 0, shaftStrength: 1,
        nightWash: 0, chromeOnDark: 0, reef: reefDay, heat: 0)

    /// `[Figma2]` skyHot #FFDDB0 to #FFF0DA by 50 percent, larger orange glow, heat shimmer.
    public static let hot = SceneLighting(
        sky: [RGBA(hex: 0xFFDDB0), .lerp(RGBA(hex: 0xFFDDB0), RGBA(hex: 0xFFF0DA), 0.28 / 0.5), .lerp(RGBA(hex: 0xFFDDB0), RGBA(hex: 0xFFF0DA), 0.9), RGBA(hex: 0xFFF0DA)],
        glow: RGBA(hex: 0xFFA64D, alpha: 0.95), starOpacity: 0, cloudOpacity: 1, moonOpacity: 0, shaftStrength: 1,
        nightWash: 0, chromeOnDark: 0, reef: reefDay, heat: 1)

    /// `[Figma2]` night sky, stars, moon, cloud at 12 percent, shafts at 35 percent, a 40 percent wash, white chrome.
    public static let night = SceneLighting(
        sky: [RGBA(hex: 0x050A24), RGBA(hex: 0x0E1A52), RGBA(hex: 0x22327A), RGBA(hex: 0x22327A)],
        glow: RGBA(hex: 0xC9D6FF, alpha: 0.45), starOpacity: 1, cloudOpacity: 0.12, moonOpacity: 1, shaftStrength: 0.35,
        nightWash: 0.40, chromeOnDark: 1, reef: reefNight, heat: 0)

    /// Midpoint of dawn and dusk `[derived]` `[sample]` (ND-02): #5A6BB8 to #FFD9B8 at the horizon, glow #FFB98A, stars 30 percent.
    public static let twilight = SceneLighting(
        sky: [RGBA(hex: 0x5A6BB8), .lerp(RGBA(hex: 0x5A6BB8), RGBA(hex: 0xFFD9B8), 0.28 / 0.45), RGBA(hex: 0xFFD9B8), RGBA(hex: 0xFFD9B8)],
        glow: RGBA(hex: 0xFFB98A, alpha: 0.8), starOpacity: 0.3, cloudOpacity: 0.5, moonOpacity: 0.3, shaftStrength: 0.6,
        nightWash: 0.15, chromeOnDark: 1, reef: zip(reefDay, reefNight).map { RGBA.lerp($0, $1, 0.5) }, heat: 0)

    /// Reef themes `[derived]` (ND-06): the same art, hue and shaft strength shifted. Shown in the Gallery for approval.
    public static let kelpForest: SceneLighting = {
        var l = day
        l.reef = [RGBA(hex: 0x1F9E86), RGBA(hex: 0x167A68), RGBA(hex: 0x0E5547), RGBA(hex: 0x063028)]
        l.shaftStrength = 0.7
        return l
    }()

    public static let lagoon: SceneLighting = {
        var l = day
        l.reef = [RGBA(hex: 0x4FC6F2), RGBA(hex: 0x2CA2E2), RGBA(hex: 0x1A7DC9), RGBA(hex: 0x0E5098)]
        l.shaftStrength = 1
        return l
    }()
}

/// Turns local time, the Appearance setting and the hot-day flag into a lighting (D-18).
public enum LightingClock {
    public enum Band: String, Sendable { case dawn, day, dusk, night }

    /// Clock bands when no sun times are known `[sample]`, in minutes after midnight.
    public static let dawnStart = 5 * 60 + 30, dayStart = 7 * 60 + 30, duskStart = 17 * 60 + 30, nightStart = 19 * 60 + 30

    /// The band and how far through it (0 to 1) for a minute of the day. With sun times, dawn and dusk are
    /// the hour either side of sunrise and sunset.
    public static func band(minute: Int, sunrise: Int? = nil, sunset: Int? = nil) -> (Band, Double) {
        let (a, b, c, d) = if let sunrise, let sunset { (sunrise - 60, sunrise + 60, sunset - 60, sunset + 60) }
                           else { (dawnStart, dayStart, duskStart, nightStart) }
        let m = ((minute % 1440) + 1440) % 1440
        switch m {
        case a..<b: return (.dawn, Double(m - a) / Double(b - a))
        case b..<c: return (.day, 0)
        case c..<d: return (.dusk, Double(m - c) / Double(d - c))
        default: return (.night, 0)
        }
    }

    /// Light holds the scene at day, Dark at night, Auto follows the clock. Hot replaces day.
    public static func lighting(minute: Int, appearance: Appearance, hotDay: Bool, sunrise: Int? = nil, sunset: Int? = nil) -> SceneLighting {
        let day = hotDay ? SceneLighting.hot : SceneLighting.day
        switch appearance {
        case .light: return day
        case .dark: return .night
        case .auto: break
        }
        let (band, t) = band(minute: minute, sunrise: sunrise, sunset: sunset)
        switch band {
        case .day: return day
        case .night: return .night
        case .dawn: return blend(from: .night, to: day, t)
        case .dusk: return blend(from: day, to: .night, t)
        }
    }

    /// Through the twilight midpoint, so the horizon warms on the way.
    private static func blend(from a: SceneLighting, to b: SceneLighting, _ t: Double) -> SceneLighting {
        t < 0.5 ? .lerp(a, .twilight, t * 2) : .lerp(.twilight, b, t * 2 - 1)
    }
}
