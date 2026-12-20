import Foundation
import Testing
@testable import SipCore

@Suite struct SceneLayoutTests {
    /// The check values of upgrade prompt 6.3 and tokens.json.
    static let vectors: [(Double, Double)] = [(0, 660), (0.5, 435), (0.58, 392.6), (0.652, 354.44), (0.68, 339.6), (1, 170)]

    @Test(arguments: vectors)
    func waterlineVectors(progress: Double, y: Double) {
        #expect(abs(SceneLayout.reference.waterline(progress: progress) - y) < 0.01)
    }

    @Test func clampsOutsideZeroToOne() {
        #expect(SceneLayout.reference.waterline(progress: -1) == 660)
        #expect(SceneLayout.reference.waterline(progress: 1.7) == 170)
    }

    @Test func heroSitsAboveTheWaterUntilPinned() {
        let h = SceneLayout.reference.hero(progress: 0.58)
        #expect(!h.pinned && !h.onWater && h.shadowOpacity == 1)
        #expect(abs(h.numberTop - (392.6 - 102)) < 0.01)
        #expect(abs(h.labelTop - (392.6 - 129)) < 0.01)
        #expect(abs(h.chipTop - (392.6 - 134)) < 0.01)
    }

    @Test func pinsTwelvePointsUnderTheDateLine() {
        let layout = SceneLayout.reference
        for p in stride(from: 0.0, through: 1.2, by: 0.01) {
            #expect(layout.hero(progress: p).labelTop >= layout.dateLineBottom + 12 - 1e-9)
        }
        let pinned = layout.hero(progress: 0.95)
        #expect(pinned.pinned)
        #expect(abs(pinned.labelTop - 136) < 1e-9)
    }

    @Test func turnsWhiteOnceTheWaterCoversTheMiddleOfTheNumber() {
        let layout = SceneLayout.reference
        var sawSwitch = false
        var last = layout.hero(progress: 0)
        for p in stride(from: 0.0, through: 1.0, by: 0.005) {
            let h = layout.hero(progress: p)
            if h.onWater { sawSwitch = true; #expect(h.waterline < h.numberTop + SceneLayout.numberHeight / 2) }
            #expect(h.shadowOpacity <= last.shadowOpacity + 1e-9, "shadow only fades as the water rises")
            last = h
        }
        #expect(sawSwitch)
        let rest = layout.hero(progress: 1)
        #expect(rest.pinned && rest.onWater && rest.shadowOpacity == 0)
    }

    @Test func otherScreensKeepGoalUnderTheDateAndEmptyAboveTheTabBar() {
        let screens: [(Double, Double)] = [(110, 700), (124, 790), (140, 860)]
        for (date, tab) in screens {
            let layout = SceneLayout(dateLineBottom: date, tabBarTop: tab)
            #expect(layout.goalLineY == date + 46)
            #expect(layout.emptyLineY == tab - 90)
            #expect(layout.waterline(progress: 0) == tab - 90 - 40)
            #expect(layout.waterline(progress: 1) == layout.goalLineY)
        }
        #expect(SceneLayout(dateLineBottom: 124, tabBarTop: 790) == .reference)
    }
}

@Suite struct LightingClockTests {
    static let cases: [(Int, LightingClock.Band)] = [
        (360, .dawn), (720, .day), (1080, .dusk), (1380, .night), (120, .night), (330, .dawn), (450, .day), (1050, .dusk), (1170, .night),
    ]

    @Test(arguments: cases)
    func bands(minute: Int, band: LightingClock.Band) {
        #expect(LightingClock.band(minute: minute).0 == band)
    }

    @Test func sunTimesMoveTheBlendsToAnHourEitherSide() {
        #expect(LightingClock.band(minute: 6 * 60 + 10, sunrise: 6 * 60 + 40, sunset: 18 * 60).0 == .dawn)
        #expect(LightingClock.band(minute: 7 * 60 + 41, sunrise: 6 * 60 + 40, sunset: 18 * 60).0 == .day)
        #expect(LightingClock.band(minute: 18 * 60 + 59, sunrise: 6 * 60 + 40, sunset: 18 * 60).0 == .dusk)
        #expect(LightingClock.band(minute: 19 * 60 + 1, sunrise: 6 * 60 + 40, sunset: 18 * 60).0 == .night)
    }

    @Test func blendsEndAtTheirNeighbours() {
        #expect(LightingClock.lighting(minute: 12 * 60, appearance: .auto, hotDay: false) == .day)
        #expect(LightingClock.lighting(minute: 12 * 60, appearance: .auto, hotDay: true) == .hot)
        #expect(LightingClock.lighting(minute: 23 * 60, appearance: .auto, hotDay: false) == .night)
        let dawnStart = LightingClock.lighting(minute: LightingClock.dawnStart, appearance: .auto, hotDay: false)
        #expect(dawnStart == .night)
        let mid = LightingClock.lighting(minute: (LightingClock.dawnStart + LightingClock.dayStart) / 2, appearance: .auto, hotDay: false)
        #expect(mid == .twilight)
    }

    @Test func appearanceOverridesTheClock() {
        #expect(LightingClock.lighting(minute: 23 * 60, appearance: .light, hotDay: false) == .day)
        #expect(LightingClock.lighting(minute: 23 * 60, appearance: .light, hotDay: true) == .hot)
        #expect(LightingClock.lighting(minute: 12 * 60, appearance: .dark, hotDay: true) == .night)
    }

    /// Interpolation never produces a colour outside its two ends.
    @Test func interpolationStaysBetweenItsEnds() {
        for m in stride(from: 0, to: 1440, by: 5) {
            let l = LightingClock.lighting(minute: m, appearance: .auto, hotDay: false)
            for (i, c) in l.sky.enumerated() {
                let ends = [SceneLighting.night.sky[i], SceneLighting.twilight.sky[i], SceneLighting.day.sky[i]]
                for k in [\RGBA.r, \RGBA.g, \RGBA.b] {
                    let values = ends.map { $0[keyPath: k] }
                    #expect(c[keyPath: k] >= values.min()! - 1e-9 && c[keyPath: k] <= values.max()! + 1e-9)
                }
            }
        }
        let half = RGBA.lerp(RGBA(hex: 0x000000), RGBA(hex: 0xFFFFFF), 0.5)
        #expect(abs(half.r - 0.5) < 1e-9)
        #expect(RGBA.lerp(RGBA(hex: 0x123456), RGBA(hex: 0xABCDEF), 2) == RGBA(hex: 0xABCDEF))
    }

    @Test func contrastMatchesKnownPairs() {
        #expect(abs(RGBA.contrast(RGBA(hex: 0xFFFFFF), RGBA(hex: 0x000000)) - 21) < 0.01)
        #expect(abs(RGBA.contrast(RGBA(hex: 0xFFFFFF), RGBA(hex: 0x0B57D0)) - 6.39) < 0.05)
    }
}

@Suite struct ReefFlockTests {
    private let found: Set<String> = ["blueTang", "clownFish", "goldenKoi", "moonJelly"]

    @Test func sameSeedAndStateGiveTheSamePositions() {
        var a = ReefFlock(seed: 42, fishCount: 12, foundIDs: found, cap: 24)
        var b = ReefFlock(seed: 42, fishCount: 12, foundIDs: found, cap: 24)
        #expect(a == b)
        // Different frame pacing, same total time: identical worlds.
        for _ in 0..<300 { a.advance(by: 1 / 60) }
        for _ in 0..<150 { b.advance(by: 1 / 30) }
        #expect(a == b)
        let c = ReefFlock(seed: 43, fishCount: 12, foundIDs: found, cap: 24)
        #expect(c.creatures.map(\.x) != ReefFlock(seed: 42, fishCount: 12, foundIDs: found, cap: 24).creatures.map(\.x))
    }

    @Test func notAdvancingIsPaused() {
        var a = ReefFlock(seed: 1, fishCount: 6, foundIDs: found, cap: 24)
        let start = a
        #expect(a.advance(by: 0) == 0)
        #expect(a == start)
        #expect(a.advance(by: 1 / 120) == 0, "less than one step carries over")
        #expect(a.creatures == start.creatures)
    }

    @Test func fishStayInsideTheWorldAndNearTheirBand() {
        var a = ReefFlock(seed: 9, fishCount: 24, foundIDs: found, cap: 24)
        for _ in 0..<(60 * 60) { a.advance(by: 1 / 60) }
        for c in a.creatures {
            #expect(c.x > -0.1 && c.x < 1.1)
            #expect(c.depth > c.band.lowerBound - 0.1 && c.depth < c.band.upperBound + 0.1)
            #expect(abs(c.tilt) <= 0.1746)
        }
    }

    @Test func buildsFromTheReefEngineState() {
        let a = ReefFlock(seed: 1, fishCount: 40, foundIDs: ["blueTang", "moonJelly"], cap: 24)
        #expect(a.creatures.filter { $0.kind == .fish }.count == 24)
        #expect(a.creatures.filter { $0.kind == .jelly }.count == 1)
        #expect(Set(a.creatures.filter { $0.kind == .fish }.map(\.speciesID)) == ["blueTang"])
        let empty = ReefFlock(seed: 1, fishCount: 3, foundIDs: [], cap: 24)
        #expect(empty.creatures.map(\.speciesID) == Array(repeating: ReefCatalog.species[0].id, count: 3))
    }
}
