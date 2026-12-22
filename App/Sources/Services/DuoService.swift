import CloudKit
import Foundation
import Observation
import OSLog
import SipCore

/// Duo and circle (13.2) behind one protocol. Only `DaySnapshot` crosses: name, percent, streak (S-01).
@MainActor
protocol SharingProviding: AnyObject {
    var partners: [Partner] { get }
    var isOnline: Bool { get }
    var accountIssue: String? { get }
    func refresh() async
    func publish(_ snapshot: DaySnapshot) async
    /// Takes back what `publish` put out. False when a partner may still read it.
    @discardableResult func stopPublishing() async -> Bool
    func createInvite(inviter: String) async throws -> Invite
    /// Joins the circle of an invite link the person opened.
    func accept(_ invite: CKShare.Metadata) async -> Bool
    func sendSplash(to partner: Partner) async -> Bool
    /// True once when a splash from today has not been shown yet.
    func takeSplash() -> Bool
    /// Ends every circle shared with this partner. False when sharing goes on; the partner then stays listed.
    @discardableResult func remove(_ partner: Partner) async -> Bool
    /// Ends every circle, for "Delete everything". False when a partner may still read something.
    @discardableResult func endAll() async -> Bool
}

struct Partner: Identifiable, Equatable, Codable, Sendable {
    let id: String
    var snapshot: DaySnapshot
    /// Daily percents received so far, by day key, for pearls and the shared streak.
    var history: [String: Int]
    /// Owners of the circles this partner is in; the default is your own circle.
    var circles = [CKCurrentUserDefaultName]
    var splashesSent: [Date] = []
    var lastSplash: Date?
    /// The splash the person has seen, kept so one that arrives with no room to show it waits for the next look.
    var shownSplash: Date?

    var splashesSentToday: Int { splashesSent.count { Calendar.current.isDateInToday($0) } }

    mutating func sentSplash(at date: Date) {
        splashesSent = splashesSent.filter { Calendar.current.isDateInToday($0) } + [date]
    }

    mutating func receivedSplash(at date: Date) { lastSplash = max(date, lastSplash ?? .distantPast) }

    /// One from an earlier day is over.
    var splashWaits: Bool {
        guard let lastSplash, Calendar.current.isDateInToday(lastSplash) else { return false }
        return lastSplash > shownSplash ?? .distantPast
    }
}

extension [Partner] {
    /// Who is left when these circles end: a circle ends for everyone in it.
    func ending(_ circles: [String]) -> [Partner] {
        compactMap { partner in
            var p = partner
            p.circles.removeAll(where: circles.contains)
            return p.circles.isEmpty ? nil : p
        }
    }
}

struct Invite: Equatable, Sendable {
    let url: URL
    let phrase: String
}

/// In-memory partner for fixtures, tests and the simulator without iCloud.
@MainActor @Observable
final class InMemorySharing: SharingProviding {
    private(set) var partners: [Partner]
    var isOnline: Bool
    var accountIssue: String? { nil }
    private(set) var published: DaySnapshot?

    init(partners: [Partner], online: Bool = true) {
        self.partners = partners
        isOnline = online
    }

    func refresh() async {}
    func publish(_ snapshot: DaySnapshot) async { published = snapshot }

    func stopPublishing() async -> Bool {
        guard isOnline else { return partners.isEmpty }
        published = nil
        return true
    }

    func createInvite(inviter: String) async throws -> Invite {
        let id = UUID().uuidString
        return Invite(url: URL(string: "https://www.icloud.com/share/\(id.prefix(12))")!,
                      phrase: PairingPhrase.phrase(shareID: id, inviter: inviter))
    }

    func accept(_ invite: CKShare.Metadata) async -> Bool { false }

    func sendSplash(to partner: Partner) async -> Bool {
        guard isOnline, let i = partners.firstIndex(where: { $0.id == partner.id }),
              SplashLimit.canSend(sentToday: partners[i].splashesSentToday) else { return false }
        partners[i].sentSplash(at: .now)
        return true
    }

    func takeSplash() -> Bool { false }

    func remove(_ partner: Partner) async -> Bool {
        guard isOnline else { return false }
        partners = partners.ending(partner.circles)
        return true
    }

    func endAll() async -> Bool {
        let ended = isOnline || partners.isEmpty
        partners = []
        published = nil
        return ended
    }

    /// "Maya" with a believable month: most days on goal, a few light ones.
    static func maya(todayKey: String, now: Date) -> Partner {
        var history: [String: Int] = [:]
        for back in 1...40 {
            let key = DayBucketing.key(todayKey, addingDays: -back)
            history[key] = [104, 98, 112, 86, 101, 120, 74, 100, 108, 95][back % 10]
        }
        history[todayKey] = 74
        return Partner(id: "maya", snapshot: DaySnapshot(displayName: "Maya", dayKey: todayKey, percent: 74, streak: 9,
                                                         updatedAt: now.addingTimeInterval(-7_200)), history: history)
    }
}

/// CloudKit shared zone owned by the inviter (13.2). Unverified until two real iCloud accounts are used (SP-5).
@MainActor @Observable
final class CloudSharing: SharingProviding {
    /// A shared zone: yours in the private database, one you joined in the shared database.
    private typealias Home = (db: CKDatabase, zone: CKRecordZone.ID)

    private static let zoneName = "Circle"
    private static let cacheKey = "duoPartners"
    /// nil when the build is not signed with iCloud; Duo then explains why it is off.
    @ObservationIgnored private let container = SharedStore.cloudKitSigned ? CKContainer(identifier: SharedStore.cloudContainer) : nil
    @ObservationIgnored private let log = Logger(subsystem: "com.example.sip", category: "duo")
    /// Counts the times publishing was stopped, or a circle ended, so a save already on its way can be taken back.
    @ObservationIgnored private var stops = 0
    private(set) var partners: [Partner]
    private(set) var isOnline = true
    private(set) var accountIssue: String?

    init() {
        // Only the newest day crosses, so past days (pearls, shared streak) and the last seen card are kept here.
        partners = SharedStore.defaults.data(forKey: Self.cacheKey).flatMap { try? JSONDecoder().decode([Partner].self, from: $0) } ?? []
    }

    func refresh() async {
        guard let container else {
            accountIssue = "Duo needs iCloud, which this build of Sip does not include."
            return
        }
        do {
            switch try await container.accountStatus() {
            case .available: accountIssue = nil
            case .noAccount: accountIssue = "Sign in to iCloud in Settings to hydrate with a friend."; return
            case .restricted: accountIssue = "iCloud is restricted on this iPhone."; return
            default: accountIssue = "iCloud is not available right now."; return
            }
            let me = try await container.userRecordID().recordName
            var theirs: [(circle: String, creator: String, record: CKRecord)] = []
            for home in try await homes(container) {
                for record in try await records(in: home) {
                    guard !Self.isMine(record, me: me), let creator = record.creatorUserRecordID?.recordName else { continue }
                    theirs.append((Self.circle(home), creator, record))
                }
            }
            // No await from here on, so a splash sent meanwhile is not lost.
            var found: [Partner] = []
            for (circle, creator, record) in theirs {
                // Render a snapshot only if its creator owns it (13.2).
                guard record.recordType == "DaySnapshot", record.recordID.recordName == Self.dayName(creator),
                      let snapshot = Self.snapshot(from: record) else { continue }
                if let i = found.firstIndex(where: { $0.id == creator }) {
                    found[i].circles.append(circle)
                    if snapshot.updatedAt > found[i].snapshot.updatedAt { found[i].snapshot = snapshot }
                } else {
                    var partner = partners.first { $0.id == creator } ?? Partner(id: creator, snapshot: snapshot, history: [:])
                    partner.snapshot = snapshot
                    partner.circles = [circle]
                    found.append(partner)
                }
            }
            for i in found.indices { found[i].history[found[i].snapshot.dayKey] = found[i].snapshot.percent }
            for (_, creator, record) in theirs where record.recordType == "Splash" && record["to"] as? String == me {
                // The server's date: a sender's clock can be wrong.
                guard let i = found.firstIndex(where: { $0.id == creator }), let at = record.modificationDate else { continue }
                found[i].receivedSplash(at: at)
            }
            keep(found)
            isOnline = true
        } catch {
            log.error("Duo refresh failed: \(error.localizedDescription, privacy: .public)")
            isOnline = ![.networkFailure, .networkUnavailable].contains((error as? CKError)?.code)
            if isOnline { accountIssue = "iCloud is not available right now." }
        }
    }

    func publish(_ snapshot: DaySnapshot) async {
        guard let container else { return }
        let before = stops
        do {
            let me = try await container.userRecordID().recordName
            for home in try await homes(container) {
                guard before == stops else { return }
                let record = CKRecord(recordType: "DaySnapshot", recordID: CKRecord.ID(recordName: Self.dayName(me), zoneID: home.zone))
                record["displayName"] = snapshot.displayName
                record["dayKey"] = snapshot.dayKey
                record["percent"] = snapshot.percent
                record["streak"] = snapshot.streak
                record["updatedAt"] = snapshot.updatedAt
                try await save(record, in: home.db)
                if before != stops { try await delete([record.recordID], in: home.db) }
            }
        } catch {
            log.error("Duo publish failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func stopPublishing() async -> Bool {
        stops += 1
        guard let container else { return true }
        do {
            let me = try await container.userRecordID().recordName
            for home in try await homes(container) {
                try await delete([CKRecord.ID(recordName: Self.dayName(me), zoneID: home.zone)], in: home.db)
            }
            return true
        } catch {
            log.error("Duo stop publishing failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func createInvite(inviter: String) async throws -> Invite {
        guard let container else { throw CKError(.missingEntitlement) }
        let db = container.privateCloudDatabase
        let zoneID = CKRecordZone.ID(zoneName: Self.zoneName)
        _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
        // A zone has one share, so a second visit shows the same invite.
        if let share = try? await db.record(for: Self.shareID(zoneID)) as? CKShare, let url = share.url,
           let phrase = (share[CKShare.SystemFieldKey.title] as? String)?.components(separatedBy: " · ").last {
            return Invite(url: url, phrase: phrase)
        }
        let phrase = PairingPhrase.phrase(shareID: UUID().uuidString, inviter: inviter)
        let share = CKShare(recordZoneID: zoneID)
        // iOS shows the title when the friend opens the link, so both can compare the code (S-03).
        share[CKShare.SystemFieldKey.title] = "Hydrate with \(inviter) · \(phrase)"
        share.publicPermission = .readWrite
        guard let url = (try await save(share, in: db) as? CKShare)?.url else { throw CKError(.internalError) }
        return Invite(url: url, phrase: phrase)
    }

    func accept(_ invite: CKShare.Metadata) async -> Bool {
        guard let container, invite.containerIdentifier == container.containerIdentifier else { return false }
        do {
            _ = try await container.accept(invite)
        } catch {
            log.error("Duo accept failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
        await refresh()
        return true
    }

    func sendSplash(to partner: Partner) async -> Bool {
        guard let container, let i = partners.firstIndex(where: { $0.id == partner.id }), let circle = partners[i].circles.first,
              SplashLimit.canSend(sentToday: partners[i].splashesSentToday) else { return false }
        // Counted before the send, so quick taps cannot pass the limit.
        let sent = Date.now
        partners[i].sentSplash(at: sent)
        do {
            let me = try await container.userRecordID().recordName
            let home = home(circle, container)
            // One record for each pair, written again each time: the zone does not grow.
            let record = CKRecord(recordType: "Splash", recordID: CKRecord.ID(recordName: "splash.\(me).\(partner.id)", zoneID: home.zone))
            record["to"] = partner.id
            record["sentAt"] = sent
            try await save(record, in: home.db)
            keep(partners)
            return true
        } catch {
            log.error("Duo splash failed: \(error.localizedDescription, privacy: .public)")
            if let i = partners.firstIndex(where: { $0.id == partner.id }) { partners[i].splashesSent.removeAll { $0 == sent } }
            return false
        }
    }

    func takeSplash() -> Bool {
        let waiting = partners.contains(where: \.splashWaits)
        if waiting {
            keep(partners.map { partner in
                var p = partner
                p.shownSplash = p.lastSplash
                return p
            })
        }
        return waiting
    }

    func remove(_ partner: Partner) async -> Bool {
        stops += 1
        guard let container else { return false }
        do {
            for circle in partner.circles { try await end(home(circle, container), container) }
        } catch {
            log.error("Duo stop sharing failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
        keep(partners.ending(partner.circles))
        return true
    }

    func endAll() async -> Bool {
        stops += 1
        keep([])
        guard let container else { return true }
        do {
            for home in try await homes(container) { try await end(home, container) }
            return true
        } catch {
            log.error("Duo end all failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - CloudKit

    /// Ends one circle. Everyone here joined by link, and CloudKit cannot remove one such person alone, so the owner's zone goes as a whole.
    private func end(_ home: Home, _ container: CKContainer) async throws {
        do {
            if home.db.databaseScope == .private {
                _ = try await home.db.deleteRecordZone(withID: home.zone)
            } else {
                // Your records stay in the owner's zone after you leave, so they go first. A participant who deletes the share leaves it.
                let me = try await container.userRecordID().recordName
                try await delete(records(in: home).filter { Self.isMine($0, me: me) }.map(\.recordID), in: home.db)
                try await delete([Self.shareID(home.zone)], in: home.db)
            }
        } catch let error as CKError where [.zoneNotFound, .userDeletedZone].contains(error.code) {
            // Already ended, here or by the other person.
        }
    }

    private func homes(_ container: CKContainer) async throws -> [Home] {
        var found: [Home] = []
        for db in [container.privateCloudDatabase, container.sharedCloudDatabase] {
            for zone in try await db.allRecordZones() where zone.zoneID.zoneName == Self.zoneName { found.append((db, zone.zoneID)) }
        }
        return found
    }

    private func home(_ circle: String, _ container: CKContainer) -> Home {
        (circle == CKCurrentUserDefaultName ? container.privateCloudDatabase : container.sharedCloudDatabase,
         CKRecordZone.ID(zoneName: Self.zoneName, ownerName: circle))
    }

    private static func circle(_ home: Home) -> String {
        home.db.databaseScope == .private ? CKCurrentUserDefaultName : home.zone.ownerName
    }

    /// Every record of a circle. Zone changes rather than a query, which needs an index in the CloudKit schema.
    private func records(in home: Home) async throws -> [CKRecord] {
        var found: [CKRecord] = []
        var token: CKServerChangeToken?
        var more = true
        while more {
            let page = try await home.db.recordZoneChanges(inZoneWith: home.zone, since: token)
            found += try page.modificationResultsByID.values.map { try $0.get().record }
            token = page.changeToken
            more = page.moreComing
        }
        return found
    }

    /// `modifyRecords` reports a refused record in its result, not by throwing.
    @discardableResult
    private func save(_ record: CKRecord, in db: CKDatabase) async throws -> CKRecord {
        let results = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys).saveResults
        guard let saved = try results[record.recordID]?.get() else { throw CKError(.internalError) }
        return saved
    }

    private func delete(_ ids: [CKRecord.ID], in db: CKDatabase) async throws {
        guard !ids.isEmpty else { return }
        for result in try await db.modifyRecords(saving: [], deleting: ids).deleteResults.values {
            do { try result.get() } catch let error as CKError where error.code == .unknownItem {}  // already gone
        }
    }

    private func keep(_ new: [Partner]) {
        partners = new
        SharedStore.defaults.set(try? JSONEncoder().encode(new), forKey: Self.cacheKey)
    }

    private static func shareID(_ zone: CKRecordZone.ID) -> CKRecord.ID { CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone) }

    /// User record names start with an underscore, which a record name must not.
    static func dayName(_ user: String) -> String { "day.\(user)" }

    private static func isMine(_ record: CKRecord, me: String) -> Bool {
        [me, CKCurrentUserDefaultName].contains(record.creatorUserRecordID?.recordName)
    }

    static func snapshot(from record: CKRecord) -> DaySnapshot? {
        guard let name = record["displayName"] as? String, let day = record["dayKey"] as? String,
              let percent = record["percent"] as? Int, let streak = record["streak"] as? Int else { return nil }
        return DaySnapshot(displayName: name.isEmpty ? "Your friend" : name, dayKey: day, percent: percent, streak: streak,
                           updatedAt: record["updatedAt"] as? Date ?? record.modificationDate ?? .now)
    }
}
