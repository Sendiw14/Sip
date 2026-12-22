import Foundation
import Observation
import SipCore

/// The one reef world of the app session, shared by Today and Reef so positions carry across a tab
/// switch (upgrade prompt 6.5). Widgets and extensions do not run it.
@Observable
@MainActor
final class ReefWorld {
    enum PauseReason: Hashable { case background, hiddenTab, cover }

    /// A constant seed: the old renderer also seeded each fish by its index, so the reef looks the same
    /// after relaunch without a stored seed (D-31).
    static let seed: UInt64 = 0x5197

    /// Stepped from the scene's Canvas each frame, so it is not observed; `generation` tells views it was rebuilt.
    @ObservationIgnored private(set) var flock: ReefFlock
    private(set) var generation = 0
    /// Any reason pauses the simulation.
    var paused: Set<PauseReason> = []
    /// `-SipSceneTime <seconds>`: the world is stepped to this time once and then held, for repeatable stills.
    let fixedTime: Double?
    /// `-SipLighting day|hot|night|twilight`: holds the lighting for repeatable stills.
    let fixedLighting: SceneLighting?

    /// Frame and cache counters for the budget checks of section 10 (Gallery `budget` page, tests).
    struct Stats {
        var framesDrawn = 0
        var staticRedraws = 0
        var drawMS: [Double] = []

        mutating func record(_ ms: Double) {
            framesDrawn += 1
            if drawMS.count < 20_000 { drawMS.append(ms) }
        }

        func percentile(_ p: Double) -> Double {
            guard !drawMS.isEmpty else { return 0 }
            let sorted = drawMS.sorted()
            return sorted[min(sorted.count - 1, Int(Double(sorted.count - 1) * p))]
        }
    }

    @ObservationIgnored var stats = Stats()

    /// M-01: the surface lean in radians, set by the tilt sensor while Today shows (0 under Reduce Motion or Low Power).
    @ObservationIgnored var tilt: Double = 0
    /// M-02: rings on the surface, as a fraction of the width and when they started. Old ones are dropped on add.
    struct Ripple { let x: Double; let start: Date }
    @ObservationIgnored private(set) var ripples: [Ripple] = []

    func ripple(atFraction x: Double) {
        let now = Date.now
        ripples = ripples.filter { now.timeIntervalSince($0.start) < 1 } + [Ripple(x: x, start: now)]
    }

    @ObservationIgnored private var built: (fish: Int, found: Set<String>)
    @ObservationIgnored private var lastFrame: Date?

    init(fixedTime: Double? = nil, fixedLighting: SceneLighting? = nil) {
        self.fixedTime = fixedTime
        self.fixedLighting = fixedLighting
        built = (0, [])
        flock = ReefFlock(seed: Self.seed, fishCount: 0, foundIDs: [], cap: SipConfig.fishDrawCap.value)
    }

    static func fromLaunchArguments(_ defaults: UserDefaults? = LaunchOptions.arguments) -> ReefWorld {
        let time = defaults?.object(forKey: "SipSceneTime").flatMap { _ in defaults?.double(forKey: "SipSceneTime") }
        let lighting: SceneLighting? = switch defaults?.string(forKey: "SipLighting") {
        case "day": .day
        case "hot": .hot
        case "night": .night
        case "twilight", "dawn", "dusk": .twilight
        default: nil
        }
        return ReefWorld(fixedTime: time, fixedLighting: lighting)
    }

    var isRunning: Bool { paused.isEmpty && fixedTime == nil }

    func pause(_ reason: PauseReason, _ on: Bool) {
        if on { paused.insert(reason) } else { paused.remove(reason) }
    }

    /// Rebuilds the creatures only when the reef engine's state changed.
    func sync(fishCount: Int, foundIDs: Set<String>, reduceMotion: Bool = false) {
        guard built.fish != fishCount || built.found != foundIDs else { return }
        built = (fishCount, foundIDs)
        var next = ReefFlock(seed: Self.seed, fishCount: fishCount, foundIDs: foundIDs, cap: SipConfig.fishDrawCap.value)
        if let fixedTime {
            next.advance(byTotal: fixedTime)
        } else if generation > 0 {
            next.continuing(from: flock, arriveInPlace: reduceMotion)
        }
        flock = next
        lastFrame = nil
        generation += 1
    }

    /// M-09: scatter fish near a touch. Returns how many scattered.
    @discardableResult
    func scatter(atX x: Double, depth: Double) -> Int { flock.scatter(fromX: x, depth: depth) }

    /// M-10: pause a tapped fish.
    func hold(_ id: Int) { flock.hold(id) }

    /// M-14: fish follow a held finger; nil lets them go.
    func attract(_ point: ReefFlock.Point?) { flock.attractor = point }

    /// Called once per drawn frame. Under Reduce Motion creatures hold a still pose.
    func frame(at date: Date, reduceMotion: Bool) {
        defer { lastFrame = date }
        guard isRunning, !reduceMotion, let last = lastFrame else { return }
        flock.advance(by: date.timeIntervalSince(last))
    }

    /// 30 frames a second in Low Power Mode or when the phone is hot (6.5), otherwise the display rate.
    static var frameInterval: Double? {
        let info = ProcessInfo.processInfo
        #if DEBUG
        // `-SipLowPower YES` shows the Low Power fallbacks on the simulator, which has no Low Power Mode (TU7.01).
        if UserDefaults.standard.bool(forKey: "SipLowPower") { return 1.0 / 30 }
        #endif
        return info.isLowPowerModeEnabled || info.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue ? 1.0 / 30 : nil
    }
}

extension ReefFlock {
    /// Steps a long span in frame-sized pieces (advance caps one call at a quarter second).
    mutating func advance(byTotal seconds: Double) {
        var left = seconds
        while left > 0 {
            advance(by: min(left, 0.2))
            left -= 0.2
        }
    }
}
