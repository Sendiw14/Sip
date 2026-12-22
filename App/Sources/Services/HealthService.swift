import Foundation
import HealthKit
import OSLog
import SipCore
import SwiftData

/// Apple Health (73, 39). Requests exactly the types in `PrivacyInventory`; never heart rate (C-08).
/// Water is written as the counted amount, with the entry id as the sync identifier so edits and undo replace it.
/// Every drink goes through `sync`, which reads the ledger, so it does not matter whether the app, the Watch, a widget,
/// Siri or a control wrote it.
@MainActor
final class HealthService {
    enum Status: Equatable { case unavailable, notDetermined, authorized, denied }
    enum Change: Equatable { case save(DrinkEntry, version: Int), delete(UUID) }

    /// Drinks changed up to here are in Health. It moves on while Health is off, so connecting never adds older drinks.
    private var syncedThrough: Date {
        get { SharedStore.defaults.object(forKey: SharedStore.Keys.healthSyncedThrough) as? Date ?? .distantFuture }
        set { SharedStore.defaults.set(newValue, forKey: SharedStore.Keys.healthSyncedThrough) }
    }
    private var running: Task<Void, Never>?
    /// Looks back this far each time, for a drink another process stamped just before the last run and saved just after.
    static let overlap: TimeInterval = 60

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

    init() {
        if syncedThrough == .distantFuture { syncedThrough = .now }
    }

    /// Runs one at a time, so an undo right after a log cannot reach Health first.
    func sync(_ context: ModelContext, writes: Bool) async {
        let previous = running
        let task = Task {
            await previous?.value
            await push(context, writes: writes)
        }
        running = task
        await task.value
    }

    private func push(_ context: ModelContext, writes: Bool) async {
        guard status == .authorized else { return syncedThrough = .now }
        let started = Date.now
        for change in Self.changes(in: context, since: syncedThrough.addingTimeInterval(-Self.overlap), writes: writes) {
            let done = switch change {
            case .save(let entry, let version): await save(entry, version: version)
            case .delete(let id): await delete(id)
            }
            // Health is closed while the phone is locked: everything from here is tried again next time.
            guard done else { return }
        }
        syncedThrough = started
    }

    /// What Health needs to hear about, oldest first. With writing turned off, only removals of drinks it already has.
    static func changes(in context: ModelContext, since: Date, writes: Bool) -> [Change] {
        let descriptor = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.updatedAt >= since }, sortBy: [SortDescriptor(\.updatedAt)])
        return ((try? context.fetch(descriptor)) ?? []).compactMap { record in
            if record.deletedAt != nil || record.countedML == 0 { return .delete(record.id) }
            return writes ? .save(record.value, version: Int(record.updatedAt.timeIntervalSince1970 * 1_000)) : nil
        }
    }

    /// False when Health was closed and the write should be tried again.
    @discardableResult
    func save(_ entry: DrinkEntry, version: Int = 1) async -> Bool {
        guard status == .authorized, entry.countedML > 0 else { return true }
        let sample = HKQuantitySample(type: water, quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(entry.countedML)),
                                      start: entry.loggedAt, end: entry.loggedAt,
                                      metadata: [HKMetadataKeySyncIdentifier: entry.id.uuidString, HKMetadataKeySyncVersion: version])
        do { try await store.save(sample) } catch { return settled(error, "save") }
        return true
    }

    @discardableResult
    func delete(_ id: UUID) async -> Bool {
        guard status == .authorized else { return true }
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [id.uuidString])
        do { _ = try await store.deleteObjects(of: water, predicate: predicate) } catch { return settled(error, "delete") }
        return true
    }

    /// Only a locked phone is worth another try; any other error would come back every time and hold up later drinks.
    private func settled(_ error: Error, _ action: String) -> Bool {
        log.error("Health \(action, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        return (error as? HKError)?.code != .errorDatabaseInaccessible
    }

    /// Removes every water sample Sip wrote (53).
    func deleteAllWritten() async {
        await running?.value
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
