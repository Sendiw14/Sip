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
