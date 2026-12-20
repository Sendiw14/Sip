import Foundation
import HealthKit
import OSLog
import SipCore

/// Apple Health (73, 39). Requests exactly the types in `PrivacyInventory`; never heart rate (C-08).
/// Water is written as the counted amount, with the entry id as the sync identifier so edits and undo replace it.
@MainActor
final class HealthService {
    enum Status: Equatable { case unavailable, notDetermined, authorized, denied }

    private let store = HKHealthStore()
    private let log = Logger(subsystem: "com.example.sip", category: "health")
    private let water = HKQuantityType(.dietaryWater)
    private let weight = HKQuantityType(.bodyMass)

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    var status: Status {
        guard isAvailable else { return .unavailable }
        switch store.authorizationStatus(for: water) {
        case .sharingAuthorized: return .authorized
        case .sharingDenied: return .denied
        default: return .notDetermined
        }
    }

    func requestAuthorization(sleep: Bool) async -> Status {
        guard isAvailable else { return .unavailable }
        var read: Set<HKObjectType> = [water, weight, HKObjectType.workoutType()]
        if sleep { read.insert(HKCategoryType(.sleepAnalysis)) }
        do {
            try await store.requestAuthorization(toShare: [water], read: read)
        } catch {
            log.error("Health authorization failed: \(error.localizedDescription, privacy: .public)")
        }
        return status
    }

    func save(_ entry: DrinkEntry, version: Int = 1) async {
        guard status == .authorized, entry.countedML > 0 else { return }
        let sample = HKQuantitySample(type: water, quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(entry.countedML)),
                                      start: entry.loggedAt, end: entry.loggedAt,
                                      metadata: [HKMetadataKeySyncIdentifier: entry.id.uuidString, HKMetadataKeySyncVersion: version])
        do { try await store.save(sample) } catch {
            log.error("Health save failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func delete(_ id: UUID) async {
        guard status == .authorized else { return }
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [id.uuidString])
        _ = try? await store.deleteObjects(of: water, predicate: predicate)
    }

    /// Removes every water sample Sip wrote (53).
    func deleteAllWritten() async {
        guard status == .authorized else { return }
        _ = try? await store.deleteObjects(of: water, predicate: HKQuery.predicateForObjects(from: .default()))
    }

    func latestWeightKg() async -> Double? {
        guard isAvailable else { return nil }
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: weight)],
                                                 sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        let sample = try? await descriptor.result(for: store).first
        return sample?.quantity.doubleValue(for: .gramUnit(with: .kilo))
    }

    func workoutMinutes(since start: Date) async -> Int {
        guard isAvailable else { return 0 }
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForSamples(withStart: start, end: nil))],
                                                 sortDescriptors: [], limit: 50)
        let workouts = (try? await descriptor.result(for: store)) ?? []
        return Int(workouts.reduce(0) { $0 + $1.duration } / 60)
    }
}
