import HealthKit
import SipCore
import SwiftData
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

    private func ledger() throws -> ModelContext {
        ModelContext(try ModelContainer(for: Schema(SipSchema.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true)))
    }

    /// Whoever wrote the drink, Health hears about it; removed and uncounted drinks leave Health.
    func testEverySourceReachesHealth() throws {
        let context = try ledger()
        let start = Date.now.addingTimeInterval(-600)
        for (i, source) in [EntrySource.manual, .widget, .siri, .notification].enumerated() {
            LedgerService.log(.water, volumeML: 250, source: source, in: context, now: start.addingTimeInterval(Double(i) * 10))
        }
        let watch = DrinkEntry(kind: .tea, volumeML: 240, loggedAt: start, timeZone: .current, dayStartMinutes: 0, source: .watch)
        WatchLink.merge(watch, in: context, now: start.addingTimeInterval(60))
        func saved(_ writes: Bool = true, since: Date) throws -> [EntrySource] {
            try HealthService.changes(in: context, since: since, writes: writes).compactMap { if case .save(let e, _) = $0 { e.source } else { nil } }
        }
        XCTAssertEqual(try saved(since: start), [.manual, .widget, .siri, .notification, .watch])
        XCTAssertEqual(try saved(since: start.addingTimeInterval(30)), [.notification, .watch])
        XCTAssertEqual(try saved(false, since: start), [], "Write water to Health is off")

        WatchLink.merge(watch, deleted: true, in: context, now: start.addingTimeInterval(120))
        let beer = try XCTUnwrap(LedgerService.log(.alcohol, volumeML: 330, source: .siri, in: context, now: start.addingTimeInterval(130)))
        XCTAssertEqual(try HealthService.changes(in: context, since: start.addingTimeInterval(100), writes: false), [.delete(watch.id), .delete(beer.id)])
    }

    /// The widget and Siri write through their own container on the same file. The app already holds the drink in memory,
    /// and must still see that it was removed there, or it stays in Health; and that nudges were paused there.
    func testChangeInAnotherContainerIsSeen() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer { for end in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + end) } }
        func open() throws -> ModelContainer {
            let schema = Schema(SipSchema.models)
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        }
        let app = try open(), widget = try open()
        let start = Date.now
        let entry = try XCTUnwrap(LedgerService.log(.water, volumeML: 250, source: .manual, in: app.mainContext, now: start))
        LedgerService.save(Profile(), in: app.mainContext, now: start)
        let held = try app.mainContext.fetch(FetchDescriptor<DrinkEntryRecord>())
        let heldProfile = try app.mainContext.fetch(FetchDescriptor<ProfileRecord>())
        XCTAssertEqual(held.map(\.deletedAt), [nil])
        XCTAssertFalse(LedgerService.isPaused(in: app.mainContext))

        LedgerService.undoLast(in: widget.mainContext, now: start.addingTimeInterval(5))
        LedgerService.setPaused(true, in: widget.mainContext)
        XCTAssertEqual(try HealthService.changes(in: app.mainContext, since: start.addingTimeInterval(-60), writes: true), [.delete(entry.id)])
        XCTAssertTrue(LedgerService.isPaused(in: app.mainContext))
        withExtendedLifetime((held, heldProfile)) {}
    }

    /// The same path end to end: a widget drink lands once, however often the sync runs, and an undo takes it out.
    func testSyncWritesOnceAndRemoves() async throws {
        try XCTSkipUnless(health.status == .authorized, "Allow Sip to write water in Health first (status: \(health.status))")
        let context = try ledger()
        let entry = try XCTUnwrap(LedgerService.log(.water, volumeML: 300, source: .widget, in: context))
        for _ in 0..<3 { await health.sync(context, writes: true) }
        var found = try await samples(for: entry.id)
        XCTAssertEqual(found.map { $0.quantity.doubleValue(for: .literUnit(with: .milli)) }, [300])
        LedgerService.undoLast(in: context)
        await health.sync(context, writes: true)
        found = try await samples(for: entry.id)
        XCTAssertTrue(found.isEmpty)
    }

    /// The widget's own button, on the store the app and the widgets share: Health has the drink when the button is done.
    func testWidgetButtonReachesHealth() async throws {
        try XCTSkipUnless(health.status == .authorized, "Allow Sip to write water in Health first (status: \(health.status))")
        let before = SharedStore.syncHealth
        defer { SharedStore.syncHealth = before }
        let context = SharedStore.shared.mainContext
        SharedStore.syncHealth = { [health] in await health.sync(context, writes: true) }

        _ = try await QuickAddIntent(.water, 333).perform()
        let entry = try XCTUnwrap(LedgerService.entries(in: context).last { $0.volumeML == 333 && $0.source == .widget })
        var found = try await samples(for: entry.id)
        XCTAssertEqual(found.count, 1)
        _ = try await UndoLastLogIntent().perform()
        found = try await samples(for: entry.id)
        XCTAssertTrue(found.isEmpty)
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
