import SipCore
import UIKit
import XCTest
@testable import Sip

/// D-23: every species has 2.0 art or the fallback, and every art name resolves to an image in the bundle.
@MainActor
final class ArtRegistryTests: XCTestCase {
    func testEverySpeciesHasArtOrFallback() {
        for species in ReefCatalog.species {
            switch ArtRegistry.source(for: species.id) {
            case .art(let name):
                let art = try! XCTUnwrap(ArtRegistry.species[species.id])
                XCTAssertEqual(art.name, name)
                XCTAssertNotNil(UIImage(named: name), "\(species.id): whole image \(name) missing")
                for layer in art.layers {
                    XCTAssertNotNil(UIImage(named: art.layerName(layer)), "\(species.id): layer \(layer) missing")
                }
            case .fallback:
                // The fallback renderer draws any species from its colours and shape.
                XCTAssert((0...2).contains(species.shape), "\(species.id) has no fallback shape")
            }
        }
    }

    func testRegistryOnlyNamesKnownSpecies() {
        let ids = Set(ReefCatalog.species.map(\.id))
        for id in ArtRegistry.species.keys { XCTAssert(ids.contains(id), "manifest species \(id) is not in the reef engine") }
        for (name, _) in ArtRegistry.scenery { XCTAssertNotNil(UIImage(named: name), "scenery \(name) missing") }
    }

    func testFourSpeciesUseArtAndTheTurtleOnlyAsAGhost() {
        XCTAssertEqual(Set(ReefCatalog.species.map(\.id).filter { ArtRegistry.source(for: $0) != .fallback }),
                       ["blueTang", "clownFish", "goldenKoi", "moonJelly"])
        XCTAssertEqual(ArtRegistry.source(for: "seaTurtle", found: false), .art("sea-turtle"))
        XCTAssertEqual(ArtRegistry.artPending.count, 11)
    }

    func testStoreRasterisesOncePerSize() {
        let store = ArtStore()
        let a = store.image("blue-tang.body", width: 136.2, scale: 3)
        let b = store.image("blue-tang.body", width: 135.8, scale: 3)
        XCTAssertNotNil(a)
        XCTAssertNotNil(b)
        XCTAssertEqual(store.count, 1)
        _ = store.image("blue-tang.body", width: 110, scale: 3)
        XCTAssertEqual(store.count, 2)
        XCTAssertNil(store.image("no-such-art", width: 50, scale: 3))
    }
}
