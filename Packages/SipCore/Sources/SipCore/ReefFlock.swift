import Foundation

/// Deterministic random numbers (SplitMix64), so the reef looks the same after relaunch (master 10.6).
public struct SplitMix: Sendable, Equatable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    public mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }

    public mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// The creatures of the shared reef world and their flocking step (upgrade prompt 6.5).
/// World units: x from 0 (left) to 1 (right), depth from 0 (surface) to 1 (sand). The view maps them to points.
public struct ReefFlock: Sendable, Equatable {
    public enum Kind: Sendable, Equatable { case fish, jelly }

    public struct Creature: Sendable, Equatable, Identifiable {
        public let id: Int
        public let speciesID: String
        public let kind: Kind
        /// Length relative to the species' drawn width, 0.8 to 1.1, so a shoal is not identical.
        public let scale: Double
        public let band: ClosedRange<Double>
        public var x: Double
        public var depth: Double
        public var vx: Double
        public var vy: Double
        /// Advances with speed; drives the tail beat or the bell pulse.
        public var phase: Double

        public var facingRight: Bool { vx >= 0 }
        /// Climb angle in radians, limited to 10 degrees (6.6).
        public var tilt: Double { max(-0.1745, min(0.1745, atan2(vy, abs(vx) + 1e-9))) }
        public var speed: Double { (vx * vx + vy * vy).squareRoot() }
    }

    /// Fixed step so the same seed and state give the same positions whatever the frame rate.
    public static let step = 1.0 / 60.0
    public static let jellyID = "moonJelly"

    public private(set) var creatures: [Creature]
    public private(set) var time: Double = 0
    /// M-14: while a finger is held on the reef, fish steer toward it. Fractions of width and height.
    public var attractor: Point?
    /// M-09: a touch scatters nearby fish for a moment; they drift back by wandering.
    private var scatterAt: Point?
    private var scatterUntil = 0.0
    /// M-10: a tapped fish pauses until this time.
    private var heldUntil: [Int: Double] = [:]
    public struct Point: Sendable, Equatable {
        public var x: Double, depth: Double
        public init(x: Double, depth: Double) { self.x = x; self.depth = depth }
    }
    public static let scatterRadius = 0.25, scatterSeconds = 0.8, holdSeconds = 3.0
    private var rng: SplitMix
    private var carry: Double = 0

    /// One fish per counted glass up to `cap`, each a found species in turn, plus the jelly when found.
    public init(seed: UInt64, fishCount: Int, foundIDs: Set<String>, cap: Int) {
        var rng = SplitMix(seed: seed)
        let pool = ReefCatalog.species.map(\.id).filter { foundIDs.contains($0) && $0 != Self.jellyID }
        let species = pool.isEmpty ? [ReefCatalog.species[0].id] : pool
        var list: [Creature] = []
        for i in 0..<max(0, min(fishCount, cap)) {
            let top = rng.range(0.30, 0.62)
            let band = top...(top + 0.14)
            let heading = rng.next() > 0.5 ? 1.0 : -1.0
            list.append(Creature(id: i, speciesID: species[i % species.count], kind: .fish, scale: rng.range(0.8, 1.1), band: band,
                                 x: rng.range(0.05, 0.95), depth: rng.range(band.lowerBound, band.upperBound),
                                 vx: heading * rng.range(0.05, 0.09), vy: 0, phase: rng.range(0, 2 * .pi)))
        }
        if foundIDs.contains(Self.jellyID) {
            list.append(Creature(id: list.count, speciesID: Self.jellyID, kind: .jelly, scale: 1, band: 0.18...0.40,
                                 x: rng.range(0.2, 0.8), depth: rng.range(0.22, 0.36), vx: 0, vy: 0, phase: 0))
        }
        creatures = list
        self.rng = rng
    }

    /// Carries positions over from the world before a rebuild, so a new fish does not reset the others (M-04).
    /// Creatures of the same kind and index keep their place; a new fish starts just past the edge nearer its
    /// home and swims in, unless `arriveInPlace` (Reduce Motion: it appears where it will stay).
    public mutating func continuing(from old: ReefFlock, arriveInPlace: Bool = false) {
        let previous = Dictionary(old.creatures.map { ("\($0.kind)-\($0.kind == .jelly ? 0 : $0.id)", $0) }, uniquingKeysWith: { a, _ in a })
        for i in creatures.indices {
            let c = creatures[i]
            if let o = previous["\(c.kind)-\(c.kind == .jelly ? 0 : c.id)"] {
                creatures[i].x = o.x
                creatures[i].depth = o.depth
                creatures[i].vx = o.vx
                creatures[i].vy = o.vy
                creatures[i].phase = o.phase
            } else if c.kind == .fish, !arriveInPlace {
                let fromLeft = c.x < 0.5
                creatures[i].x = fromLeft ? -0.08 : 1.08
                creatures[i].vx = (fromLeft ? 1 : -1) * max(abs(c.vx), 0.08)
            }
        }
        time = old.time
    }

    /// M-09: fish within `scatterRadius` of the touch dart away, faster than they cruise, for `scatterSeconds`.
    /// Returns how many fish scattered (the haptic plays only when one did).
    @discardableResult
    public mutating func scatter(fromX x: Double, depth: Double) -> Int {
        scatterAt = Point(x: x, depth: depth)
        scatterUntil = time + Self.scatterSeconds
        return creatures.filter { $0.kind == .fish && Self.distance($0, x, depth) < Self.scatterRadius }.count
    }

    /// M-10: the fish stops where it is for `holdSeconds`, so its tag can open beside it.
    public mutating func hold(_ id: Int) {
        heldUntil[id] = time + Self.holdSeconds
    }

    public func isHeld(_ id: Int) -> Bool { (heldUntil[id] ?? 0) > time }

    static func distance(_ c: Creature, _ x: Double, _ depth: Double) -> Double {
        ((c.x - x) * (c.x - x) + (c.depth - depth) * (c.depth - depth)).squareRoot()
    }

    /// Advances the world by `dt` seconds in fixed steps. Returns the number of steps taken.
    @discardableResult
    public mutating func advance(by dt: Double) -> Int {
        carry += max(0, min(dt, 0.25))
        var n = 0
        while carry >= Self.step {
            tick()
            carry -= Self.step
            n += 1
        }
        return n
    }

    private mutating func tick() {
        let dt = Self.step
        time += dt
        let fish = creatures.indices.filter { creatures[$0].kind == .fish }
        var next = creatures
        let scatter = scatterUntil > time ? scatterAt : nil
        for i in fish {
            let c = creatures[i]
            if isHeld(c.id) {
                // Paused: hold the place, keep a slow fin beat.
                next[i].phase = c.phase + 2 * .pi * 1.2 * dt
                continue
            }
            var (sx, sy, ax, ay, cx, cy, count) = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
            for j in fish where j != i {
                let o = creatures[j]
                let dx = c.x - o.x, dy = c.depth - o.depth
                let d2 = dx * dx + dy * dy
                guard d2 < 0.04 else { continue }  // neighbours within 0.2
                if d2 < 0.0036 { sx += dx / (d2 + 1e-4); sy += dy / (d2 + 1e-4) }  // separation inside 0.06
                if o.speciesID == c.speciesID { ax += o.vx; ay += o.vy; cx += o.x; cy += o.depth; count += 1 }
            }
            var fx = sx * 0.00002, fy = sy * 0.00002
            if count > 0 {
                fx += (ax / count - c.vx) * 0.6 + (cx / count - c.x) * 0.25
                fy += (ay / count - c.vy) * 0.6 + (cy / count - c.depth) * 0.25
            }
            fx += rng.range(-0.02, 0.02)  // wander
            fy += rng.range(-0.02, 0.02)
            if c.x < 0.04 { fx += 0.3 } else if c.x > 0.96 { fx -= 0.3 }  // bounds
            var top = 0.11, rise = 0.03
            if let a = attractor {
                // Follow the finger, ignoring the depth band while it holds.
                fx += (a.x - c.x) * 1.2
                fy += (a.depth - c.depth) * 1.2
                rise = 0.08
            } else if c.depth < c.band.lowerBound { fy += 0.2 } else if c.depth > c.band.upperBound { fy -= 0.2 }  // depth band
            if let s = scatter {
                let d = Self.distance(c, s.x, s.depth)
                if d < Self.scatterRadius {
                    fx += (c.x - s.x) / max(d, 0.02) * 6
                    fy += (c.depth - s.depth) / max(d, 0.02) * 6
                    top = 0.35
                    rise = 0.2
                }
            }
            var vx = c.vx + fx * dt, vy = c.vy + fy * dt
            let speed = (vx * vx + vy * vy).squareRoot()
            let limited = min(max(speed, 0.04), top)
            if speed > 0 { vx *= limited / speed; vy *= limited / speed }
            vy = max(-rise, min(rise, vy))
            next[i].vx = vx
            next[i].vy = vy
            next[i].x = c.x + vx * dt
            next[i].depth = c.depth + vy * dt
            // Tail beat: 2 to 3.5 beats a second, faster with speed (6.6).
            next[i].phase = c.phase + 2 * .pi * (2 + 1.5 * (limited - 0.04) / 0.07) * dt
        }
        for i in creatures.indices where creatures[i].kind == .jelly {
            // A pulse every 2.4 s lifts the jelly; it sinks slowly between.
            var c = creatures[i]
            c.phase = (c.phase + dt / 2.4).truncatingRemainder(dividingBy: 1)
            let lift = c.phase < 0.25 ? -0.03 : 0.008
            c.depth = min(max(c.depth + lift * dt, c.band.lowerBound), c.band.upperBound)
            c.x += sin(time * 0.2 + Double(c.id)) * 0.004 * dt
            next[i] = c
        }
        creatures = next
    }
}
