import Foundation
import SipCore
import XCTest
@testable import Sip

/// ReefWorld pause rules (6.5, section 10 idle cost) and the Gallery catalog (11.2).
@MainActor
final class SceneEngineTests: XCTestCase {
    private let found: Set<String> = ["blueTang", "clownFish", "moonJelly"]

    func testFramesStepOnlyWhileRunning() {
        let world = ReefWorld()
        world.sync(fishCount: 8, foundIDs: found)
        let start = world.flock
        let t0 = Date()
        world.frame(at: t0, reduceMotion: false)
        world.frame(at: t0.addingTimeInterval(0.5), reduceMotion: false)
        XCTAssertNotEqual(world.flock, start, "a running world steps")

        for reason in [ReefWorld.PauseReason.background, .hiddenTab, .cover] {
            world.pause(reason, true)
            let held = world.flock
            world.frame(at: t0.addingTimeInterval(1), reduceMotion: false)
            world.frame(at: t0.addingTimeInterval(2), reduceMotion: false)
            XCTAssertEqual(world.flock, held, "\(reason) pauses the world")
            XCTAssertFalse(world.isRunning)
            world.pause(reason, false)
        }
        XCTAssertTrue(world.isRunning)
    }

    func testReduceMotionHoldsAStillPose() {
        let world = ReefWorld()
        world.sync(fishCount: 8, foundIDs: found)
        let held = world.flock
        let t0 = Date()
        world.frame(at: t0, reduceMotion: true)
        world.frame(at: t0.addingTimeInterval(1), reduceMotion: true)
        XCTAssertEqual(world.flock, held)
    }

    func testRebuildsOnlyWhenTheReefChanges() {
        let world = ReefWorld()
        world.sync(fishCount: 8, foundIDs: found)
        let generation = world.generation
        world.sync(fishCount: 8, foundIDs: found)
        XCTAssertEqual(world.generation, generation)
        world.sync(fishCount: 9, foundIDs: found)
        XCTAssertEqual(world.generation, generation + 1)
    }

    func testFixedTimeGivesTheSameStill() {
        let a = ReefWorld(fixedTime: 12), b = ReefWorld(fixedTime: 12)
        a.sync(fishCount: 10, foundIDs: found)
        b.sync(fishCount: 10, foundIDs: found)
        XCTAssertEqual(a.flock, b.flock)
        XCTAssertFalse(a.isRunning, "fixed time never steps")
        XCTAssertEqual(a.flock.time, 12, accuracy: 1.0 / 60)
    }

    func testEveryScreenIdHasAGalleryEntry() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "design/sip2/screens.json")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let ids = try XCTUnwrap(json["screens"] as? [[String: Any]]).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids.count, 69)
        for id in ids { XCTAssertNotNil(Gallery.entries[id], "\(id) has no Gallery entry") }
        XCTAssertEqual(Set(Gallery.entries.keys), Set(ids), "Gallery names an id that is not in screens.json")
    }
}
