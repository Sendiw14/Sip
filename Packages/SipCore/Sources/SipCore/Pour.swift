import Foundation

/// Hold to pour (upgrade prompt 7.2): the amount for a hold, the haptic ticks and what a release does.
/// The view owns the gesture; this owns every number, so it can be tested without a screen.
public struct PourSession: Equatable, Sendable {
    public enum Release: Equatable, Sendable {
        /// Log this many millilitres through the quick-add use case.
        case log(Int)
        /// Under the minimum: nothing happens and nothing is said.
        case cancelSilently
        /// Released over the cancel zone: nothing is logged, one light tap.
        case cancelled
    }

    /// Flow `[sample]`: 50 ml a second for the first 0.5 s, then 120 ml a second, in 10 ml steps.
    public static let slowRate = 50.0, fastRate = 120.0, slowFor = 0.5
    public static let stepML = 10, tickML = 50, limitML = 1_000, minimumML = 30
    /// Arming: held 0.25 s without moving more than 10 pt.
    public static let armDelay = 0.25, armSlop = 10.0
    /// The hint shows until the user has poured this many times `[sample]`.
    public static let hintPours = 3

    public private(set) var heldFor: Double = 0
    /// True while the finger is over the cancel zone (above the waterline or on the bottom chrome).
    public var overCancelZone = false

    public init() {}

    public static func amount(heldFor t: Double) -> Int {
        let raw = t <= slowFor ? slowRate * max(t, 0) : slowRate * slowFor + fastRate * (t - slowFor)
        return min(limitML, Int(raw) / stepML * stepML)
    }

    public var amount: Int { Self.amount(heldFor: heldFor) }
    public var atLimit: Bool { amount >= Self.limitML }
    /// What the preview adds: nothing while over the cancel zone.
    public var previewML: Int { overCancelZone ? 0 : amount }

    /// Advances the hold. Returns the 50 ml ticks crossed and whether the limit was reached in this step.
    public mutating func advance(by dt: Double) -> (ticks: Int, reachedLimit: Bool) {
        let before = amount
        heldFor += max(dt, 0)
        let after = amount
        return (after / Self.tickML - before / Self.tickML, before < Self.limitML && after >= Self.limitML)
    }

    /// Tick strength grows with the amount, 0.4 to 1.
    public static func tickIntensity(amount: Int) -> Double { min(1, 0.4 + Double(amount) / Double(limitML) * 0.6) }

    public var release: Release {
        if overCancelZone { return .cancelled }
        return amount >= Self.minimumML ? .log(amount) : .cancelSilently
    }

    /// The chip near the finger.
    public func chipTitle(_ format: (Int) -> String) -> String { "+\(format(previewML))" }
    public var chipSubtitle: String {
        if overCancelZone { return "Release to cancel" }
        return atLimit ? "That is 1 litre. Release to log" : "Release to log"
    }
}

/// Tap to log haptic `[sample]`: 0.4 plus the amount over 1,000, capped at 1 (7.4).
public func logHapticIntensity(ml: Int) -> Double { min(1, 0.4 + Double(ml) / 1_000) }
