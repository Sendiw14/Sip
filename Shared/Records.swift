import Foundation
import SipCore
import SwiftData

/// CloudKit-compatible rules (7.4): every property defaulted, no unique constraints.
@Model
final class DrinkEntryRecord {
    var id: UUID = UUID()
    var kindID: String = DrinkKind.water.rawValue
    var volumeML: Int = 0
    var factorPercent: Int = 100
    var countedML: Int = 0
    var loggedAt: Date = Date.distantPast
    var tzID: String = ""
    var dayKey: String = ""
    var source: String = EntrySource.manual.rawValue
    var note: String?
    var deletedAt: Date?
    var updatedAt: Date = Date.distantPast

    init(_ entry: DrinkEntry, now: Date) {
        id = entry.id
        apply(entry, now: now)
    }

    func apply(_ entry: DrinkEntry, now: Date) {
        kindID = entry.kind.rawValue
        volumeML = entry.volumeML
        factorPercent = entry.factorPercent
        countedML = entry.countedML
        loggedAt = entry.loggedAt
        tzID = entry.tzID
        dayKey = entry.dayKey
        source = entry.source.rawValue
        note = entry.note
        updatedAt = now
    }

    var value: DrinkEntry {
        var entry = DrinkEntry(id: id, kind: DrinkKind(rawValue: kindID) ?? .water, volumeML: volumeML,
                               factorPercent: factorPercent, loggedAt: loggedAt,
                               timeZone: TimeZone(identifier: tzID) ?? .current, dayStartMinutes: 0,
                               source: EntrySource(rawValue: source) ?? .manual, note: note)
        // Stored values win so history stays stable if factors or the day start change later.
        entry.countedML = countedML
        entry.dayKey = dayKey
        return entry
    }
}

/// Singleton profile, stored as JSON so new settings never need a schema change.
@Model
final class ProfileRecord {
    var json: Data = Data()
    var updatedAt: Date = Date.distantPast
    init(json: Data) { self.json = json }
}

enum SipSchema {
    static let models: [any PersistentModel.Type] = [DrinkEntryRecord.self, ProfileRecord.self]
}
