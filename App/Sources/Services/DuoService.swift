import CloudKit
import Foundation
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
    func createInvite(inviter: String) async throws -> Invite
    func sendSplash(to partner: Partner) async -> Bool
    func remove(_ partner: Partner) async
}

struct Partner: Identifiable, Equatable, Sendable {
    let id: String
    var snapshot: DaySnapshot
    /// Daily percents received so far, by day key, for pearls and the shared streak.
    var history: [String: Int]
    var muted = false
    var splashesSentToday = 0
}

struct Invite: Equatable, Sendable {
    let url: URL
    let phrase: String
    let expires: Date
}

/// In-memory partner for fixtures, tests and the simulator without iCloud.
@MainActor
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

    func createInvite(inviter: String) async throws -> Invite {
        let id = UUID().uuidString
        return Invite(url: URL(string: "https://www.icloud.com/share/\(id.prefix(12))")!,
                      phrase: PairingPhrase.phrase(shareID: id, inviter: inviter), expires: .now.addingTimeInterval(48 * 3_600))
    }

    func sendSplash(to partner: Partner) async -> Bool {
        guard isOnline, let i = partners.firstIndex(of: partner), SplashLimit.canSend(sentToday: partners[i].splashesSentToday) else { return false }
        partners[i].splashesSentToday += 1
        return true
    }

    func remove(_ partner: Partner) async { partners.removeAll { $0.id == partner.id } }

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
@MainActor
final class CloudSharing: SharingProviding {
    /// nil when the build is not signed with iCloud; Duo then explains why it is off.
    private let container = SharedStore.cloudKitSigned ? CKContainer(identifier: SharedStore.cloudContainer) : nil
    private let zoneID = CKRecordZone.ID(zoneName: "Circle")
    private let log = Logger(subsystem: "com.example.sip", category: "duo")
    private(set) var partners: [Partner] = []
    private(set) var isOnline = true
    private(set) var accountIssue: String?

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
            let shared = container.sharedCloudDatabase
            var found: [Partner] = []
            for zone in try await shared.allRecordZones() {
                let query = CKQuery(recordType: "DaySnapshot", predicate: NSPredicate(value: true))
                let (results, _) = try await shared.records(matching: query, inZoneWith: zone.zoneID)
                for case (_, .success(let record)) in results {
                    // Render a snapshot only if its creator owns it (13.2).
                    guard record.creatorUserRecordID?.recordName == record.recordID.recordName,
                          let snapshot = Self.snapshot(from: record) else { continue }
                    found.append(Partner(id: record.recordID.recordName, snapshot: snapshot, history: [snapshot.dayKey: snapshot.percent]))
                }
            }
            partners = found
            isOnline = true
        } catch {
            log.error("Duo refresh failed: \(error.localizedDescription, privacy: .public)")
            isOnline = false
        }
    }

    func publish(_ snapshot: DaySnapshot) async {
        guard accountIssue == nil, let container, let me = try? await container.userRecordID() else { return }
        let record = CKRecord(recordType: "DaySnapshot", recordID: CKRecord.ID(recordName: me.recordName, zoneID: zoneID))
        record["displayName"] = snapshot.displayName
        record["dayKey"] = snapshot.dayKey
        record["percent"] = snapshot.percent
        record["streak"] = snapshot.streak
        record["updatedAt"] = snapshot.updatedAt
        _ = try? await container.privateCloudDatabase.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys)
    }

    func createInvite(inviter: String) async throws -> Invite {
        guard let container else { throw CKError(.missingEntitlement) }
        let db = container.privateCloudDatabase
        _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
        let share = CKShare(recordZoneID: zoneID)
        share[CKShare.SystemFieldKey.title] = "Hydrate with \(inviter)"
        share.publicPermission = .readWrite
        _ = try await db.modifyRecords(saving: [share], deleting: [])
        guard let url = share.url else { throw CKError(.internalError) }
        return Invite(url: url, phrase: PairingPhrase.phrase(shareID: share.recordID.recordName, inviter: inviter),
                      expires: .now.addingTimeInterval(48 * 3_600))
    }

    func sendSplash(to partner: Partner) async -> Bool {
        guard let container, let i = partners.firstIndex(of: partner), SplashLimit.canSend(sentToday: partners[i].splashesSentToday) else { return false }
        let record = CKRecord(recordType: "Splash", recordID: CKRecord.ID(zoneID: zoneID))
        record["to"] = partner.id
        record["sentAt"] = Date()
        do {
            _ = try await container.privateCloudDatabase.modifyRecords(saving: [record], deleting: [])
            partners[i].splashesSentToday += 1
            return true
        } catch { return false }
    }

    func remove(_ partner: Partner) async { partners.removeAll { $0.id == partner.id } }

    static func snapshot(from record: CKRecord) -> DaySnapshot? {
        guard let name = record["displayName"] as? String, let day = record["dayKey"] as? String,
              let percent = record["percent"] as? Int, let streak = record["streak"] as? Int else { return nil }
        return DaySnapshot(displayName: name, dayKey: day, percent: percent, streak: streak,
                           updatedAt: record["updatedAt"] as? Date ?? record.modificationDate ?? .now)
    }
}
