import XCTest
@testable import Sip

/// TU2.07: the dial moves in 10 ml detents. The view plays one selection haptic each time the volume changes,
/// so the number of changes along a drag is the number of ticks.
@MainActor
final class VolumeDialTests: XCTestCase {
    private let range = 10...2_000

    private func ticks(from start: Int, along drag: [CGFloat]) -> Int {
        var value = start, count = 0
        for x in drag {
            let next = VolumeDial.detent(from: start, translation: x, in: range)
            if next != value { count += 1 }
            value = next
        }
        return count
    }

    func testDetentsAreTenMillilitresEveryEightPoints() {
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: 0, in: range), 250)
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: -8, in: range), 260, "dragging left raises the amount")
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: 8, in: range), 240)
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: -80, in: range), 350)
    }

    func testValueSnapsToTheNearestDetent() {
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: -3.9, in: range), 250)
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: -4.1, in: range), 260)
        XCTAssertEqual(VolumeDial.detent(from: 250, translation: 4.1, in: range), 240)
    }

    func testOneTickPerDetentCrossed() {
        let drag = stride(from: 0, through: -80, by: -0.5).map { CGFloat($0) }
        XCTAssertEqual(ticks(from: 250, along: drag), 10, "80 pt crosses ten detents")
        XCTAssertEqual(ticks(from: 250, along: [-1, -2, -3, -2, -1]), 0, "a finger resting on a detent stays quiet")
        XCTAssertEqual(ticks(from: 250, along: drag + drag.reversed()), 20, "the way back ticks again")
    }

    func testNoTicksPastTheEnds() {
        XCTAssertEqual(VolumeDial.detent(from: 1_990, translation: -400, in: range), 2_000)
        XCTAssertEqual(VolumeDial.detent(from: 20, translation: 400, in: range), 10)
        XCTAssertEqual(ticks(from: 1_990, along: stride(from: 0, through: -400, by: -1).map { CGFloat($0) }), 1)
        XCTAssertEqual(ticks(from: 20, along: stride(from: 0, through: 400, by: 1).map { CGFloat($0) }), 1)
    }
}
