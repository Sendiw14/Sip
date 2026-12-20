import HealthKit
import SipCore
import XCTest
@testable import Sip

/// Writes, replaces and deletes a water sample through the real HealthService on the simulator's Health store.
/// Needs water sharing allowed once for Sip (Connect Health in onboarding or You); skipped otherwise.
@MainActor
final class HealthTests: XCTestCase {
    private let store = HKHealthStore()
    private let health = HealthService()

    private func samples(for id: UUID) async throws -> [HKQuantitySample] {
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [id.uuidString])
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.dietaryWater), predicate: predicate)],
                                                 sortDescriptors: [])
        return try await descriptor.result(for: store)
    }

    func testSaveReplaceAndDeleteWater() async throws {
        try XCTSkipUnless(health.status == .authorized, "Allow Sip to write water in Health first (status: \(health.status))")
        let entry = DrinkEntry(kind: .water, volumeML: 400, loggedAt: .now, timeZone: .current, dayStartMinutes: 0)
        await health.save(entry)
        var found = try await samples(for: entry.id)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.quantity.doubleValue(for: .literUnit(with: .milli)), 400)

        // An edit saves a higher sync version with the same id; Health keeps one sample.
        let edited = DrinkEntry(id: entry.id, kind: .coffee, volumeML: 250, loggedAt: entry.loggedAt, timeZone: .current, dayStartMinutes: 0)
        await health.save(edited, version: 2)
        found = try await samples(for: entry.id)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.quantity.doubleValue(for: .literUnit(with: .milli)), Double(edited.countedML))

        await health.delete(entry.id)
        found = try await samples(for: entry.id)
        XCTAssertTrue(found.isEmpty)
    }
}
