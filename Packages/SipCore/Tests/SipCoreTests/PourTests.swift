import Testing
@testable import SipCore

@Suite struct PourTests {
    @Test func flowIsSlowThenFastInTenMillilitreSteps() {
        #expect(PourSession.amount(heldFor: 0) == 0)
        #expect(PourSession.amount(heldFor: 0.5) == 20)  // 25 ml rounds down to the 10 ml step
        #expect(PourSession.amount(heldFor: 1.0) == 80)  // 25 + 60 = 85
        #expect(PourSession.amount(heldFor: 2.5) == 260) // 25 + 240 = 265
        #expect(PourSession.amount(heldFor: 60) == 1_000)
    }

    @Test func ticksEveryFiftyAndOnceAtTheLimit() {
        var s = PourSession()
        var ticks = 0, limits = 0
        for _ in 0..<(12 * 60) {
            let r = s.advance(by: 1.0 / 60)
            ticks += r.ticks
            limits += r.reachedLimit ? 1 : 0
        }
        #expect(s.amount == 1_000)
        #expect(ticks == 20)
        #expect(limits == 1)
        #expect(s.chipSubtitle == "That is 1 litre. Release to log")
    }

    @Test func releaseLogsCancelsOrIsSilent() {
        var s = PourSession()
        _ = s.advance(by: 0.4)  // 20 ml
        #expect(s.release == .cancelSilently)
        _ = s.advance(by: 0.6)
        #expect(s.release == .log(80))
        s.overCancelZone = true
        #expect(s.release == .cancelled)
        #expect(s.previewML == 0)
        #expect(s.chipSubtitle == "Release to cancel")
        s.overCancelZone = false
        #expect(s.previewML == 80)
    }

    @Test func hapticStrengthGrowsAndCaps() {
        #expect(logHapticIntensity(ml: 250) == 0.65)
        #expect(logHapticIntensity(ml: 900) == 1)
        #expect(PourSession.tickIntensity(amount: 0) == 0.4)
        #expect(PourSession.tickIntensity(amount: 1_000) == 1)
    }
}

@Suite struct ArrivalTests {
    @Test func aNewFishSwimsInAndTheOthersKeepTheirPlace() {
        var old = ReefFlock(seed: 7, fishCount: 3, foundIDs: ["blueTang"], cap: 30)
        old.advance(by: 0.2)
        var next = ReefFlock(seed: 7, fishCount: 4, foundIDs: ["blueTang"], cap: 30)
        next.continuing(from: old)
        for i in 0..<3 { #expect(next.creatures[i].x == old.creatures[i].x) }
        let new = next.creatures[3]
        #expect(new.x < 0 || new.x > 1)
        #expect((new.x < 0) == (new.vx > 0))
        var still = ReefFlock(seed: 7, fishCount: 4, foundIDs: ["blueTang"], cap: 30)
        let home = still.creatures[3].x
        still.continuing(from: old, arriveInPlace: true)
        #expect(still.creatures[3].x == home)
    }
}

@Suite struct SkyTextTests {
    @Test func whiteOnlyWhereTheSkyIsDark() {
        #expect(!SceneLighting.day.prefersWhiteText(atFraction: 0.15))
        #expect(!SceneLighting.hot.prefersWhiteText(atFraction: 0.35))
        #expect(SceneLighting.night.prefersWhiteText(atFraction: 0.15))
        #expect(SceneLighting.night.prefersWhiteText(atFraction: 0.35))
    }
}

@Suite struct ReefTouchTests {
    /// `advance` takes at most 0.25 s a call, as a frame would.
    private func run(_ f: inout ReefFlock, _ seconds: Double) {
        for _ in 0..<Int(seconds / 0.05) { f.advance(by: 0.05) }
    }

    private func flock() -> ReefFlock {
        ReefFlock(seed: 7, fishCount: 6, foundIDs: ["blueTang", "clownFish", "goldenKoi"], cap: 6)
    }

    @Test func scatterPushesNearFishAwayAndTheyComeBack() {
        var f = flock()
        run(&f, 1)
        let target = f.creatures[0]
        let before = target.x
        let n = f.scatter(fromX: target.x + 0.03, depth: target.depth)
        #expect(n >= 1)
        run(&f, 0.5)
        let moved = f.creatures[0].x - before
        #expect(moved < -0.02, "fish moved \(moved) instead of away from the touch")
        // After the scatter window speeds fall back to cruising.
        run(&f, 2)
        #expect(f.creatures.filter { $0.kind == .fish }.allSatisfy { $0.speed <= 0.111 })
    }

    @Test func heldFishStaysPutThenSwimsOn() {
        var f = flock()
        run(&f, 1)
        let id = f.creatures[2].id
        let x = f.creatures[2].x
        f.hold(id)
        run(&f, 2)
        #expect(f.isHeld(id))
        #expect(abs(f.creatures[2].x - x) < 1e-9)
        run(&f, 1.5)
        #expect(!f.isHeld(id))
        #expect(abs(f.creatures[2].x - x) > 0.01)
    }

    @Test func fishFollowAHeldFinger() {
        var f = flock()
        f.attractor = .init(x: 0.5, depth: 0.8)
        run(&f, 6)
        let mean = f.creatures.filter { $0.kind == .fish }.map(\.depth).reduce(0, +) / 6
        #expect(mean > 0.65, "mean depth \(mean)")
    }
}
