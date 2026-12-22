import Foundation
import SipCore
import SwiftData
import WatchConnectivity

/// Phone and Watch keep their own stores and exchange drinks by id, so a drink is never counted twice (77).
/// The Watch sends each drink it logs; the phone sends today's goal and total back for the ring.
@MainActor
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    var onReceive: (() -> Void)?
    /// Both devices: the link is ready, or on the phone the Watch or its app changed.
    var onActivate: (() -> Void)?
    /// Phone: the drinks the Watch says it still holds and has finished sending. A drink here that this phone has never
    /// seen was lost on the way, or was deleted here along with everything else; only the person knows which (77).
    var onWatchList: (([Transfer]) -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Drinks logged before the session was ready. Kept on disk, so closing the app at once does not lose them.
    private static var waiting: [[String: Any]] {
        get { UserDefaults.standard.array(forKey: "watchLinkWaiting") as? [[String: Any]] ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "watchLinkWaiting") }
    }

    /// Watch: send a drink, or its removal, to the phone. Phone: send back the removal of a drink that came from the Watch.
    /// A live message lands at once when the other app is reachable; the queued `transferUserInfo` survives it being away.
    /// Both may arrive, in any order; `merge` keeps one. What arrives is never sent on, so the two cannot loop.
    func send(_ entry: DrinkEntry, deleted: Bool = false) {
        guard WCSession.isSupported() else { return }
        let payload = Self.encode(entry, deleted: deleted)
        guard WCSession.default.activationState == .activated else { return Self.waiting.append(payload) }
        transfer(payload)
    }

    private func transfer(_ payload: [String: Any]) {
        #if os(iOS)
        guard WCSession.default.isWatchAppInstalled else { return }
        #endif
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        WCSession.default.transferUserInfo(payload)
    }

    /// Phone: tell the Watch today's numbers, unit and day start. Only the latest context is kept, which is what the ring needs.
    func sendToday(goalML: Int, countedML: Int, dayKey: String, unit: VolumeUnit, dayStartMinutes: Int) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        #if os(iOS)
        guard WCSession.default.isWatchAppInstalled else { return }
        #endif
        try? WCSession.default.updateApplicationContext(
            PhoneToday(goalML: goalML, countedML: countedML, dayKey: dayKey, sentAt: Date.now.timeIntervalSince1970, unit: unit,
                       dayStartMinutes: dayStartMinutes).payload)
    }

    #if os(watchOS)
    /// Watch: tell the phone which of today's drinks are here. One still on its way is left out, so it is not asked about.
    func sendList(_ entries: [DrinkEntry]) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let onTheWay = Set((WCSession.default.outstandingUserInfoTransfers.map(\.userInfo) + Self.waiting).compactMap { $0["id"] as? String })
        let settled = entries.filter { !onTheWay.contains($0.id.uuidString) }.map { Self.encode($0) }
        try? WCSession.default.updateApplicationContext(["drinks": settled])
    }

    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: Error?) {
        Task { @MainActor in onReceive?() }
    }
    #endif

    /// The Watch's drinks from today or yesterday that this phone has no record of, not even a removed one.
    static func unknown(_ list: [Transfer], in context: ModelContext, now: Date = .now) -> [DrinkEntry] {
        let dayStart = LedgerService.profile(in: context).dayStartMinutes
        let yesterday = DayBucketing.key(DayBucketing.dayKey(for: now, timeZone: .current, dayStartMinutes: dayStart), addingDays: -1)
        return list.map { $0.entry(dayStartMinutes: dayStart) }.filter { entry in
            let id = entry.id
            let known = try? context.fetchCount(FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.id == id }))
            return known == 0 && entry.dayKey >= yesterday
        }
    }

    /// Inserts a drink from the other device unless its id is already stored, or removes it. A removal that arrives
    /// first is stored as removed, so the drink cannot come back after it. Returns true when something changed.
    @discardableResult
    static func merge(_ entry: DrinkEntry, deleted: Bool = false, in context: ModelContext, now: Date = .now) -> Bool {
        let id = entry.id
        let stored = try? context.fetch(FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.id == id })).first
        if let stored, !deleted || stored.deletedAt != nil { return false }
        let record = stored ?? DrinkEntryRecord(entry, now: now)
        if stored == nil { context.insert(record) }
        if deleted {
            record.deletedAt = now
            record.updatedAt = now
        }
        try? context.save()
        return true
    }

    static func encode(_ e: DrinkEntry, deleted: Bool = false) -> [String: Any] {
        ["id": e.id.uuidString, "kind": e.kind.rawValue, "volumeML": e.volumeML, "factor": e.factorPercent,
         "loggedAt": e.loggedAt.timeIntervalSince1970, "tz": e.tzID, "deleted": deleted]
    }

    /// The validated fields of one transferred drink, checked before it crosses actors.
    struct Transfer: Sendable {
        let id: UUID, kind: DrinkKind, volumeML: Int, factor: Int?, loggedAt: Date, tz: TimeZone, deleted: Bool

        init?(_ info: [String: Any]) {
            guard let idString = info["id"] as? String, let id = UUID(uuidString: idString),
                  let kindRaw = info["kind"] as? String, let kind = DrinkKind(rawValue: kindRaw),
                  let volume = info["volumeML"] as? Int, (1...2_000).contains(volume),
                  let at = info["loggedAt"] as? Double else { return nil }
            self.id = id
            self.kind = kind
            volumeML = volume
            factor = (info["factor"] as? Int).map { min(max($0, 0), 100) }
            loggedAt = Date(timeIntervalSince1970: at)
            tz = (info["tz"] as? String).flatMap(TimeZone.init(identifier:)) ?? .current
            deleted = info["deleted"] as? Bool ?? false
        }

        func entry(dayStartMinutes: Int) -> DrinkEntry {
            DrinkEntry(id: id, kind: kind, volumeML: volumeML, factorPercent: factor, loggedAt: loggedAt,
                       timeZone: tz, dayStartMinutes: dayStartMinutes, source: .watch)
        }
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        guard state == .activated else { return }
        #if os(watchOS)
        // What the phone sent while this app was closed.
        receiveToday(session.receivedApplicationContext)
        #endif
        Task { @MainActor in
            let payloads = Self.waiting
            Self.waiting = []
            payloads.forEach(transfer)
            onActivate?()
        }
        #if os(iOS)
        receiveList(session.receivedApplicationContext)
        #endif
    }

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    /// A Watch app installed just now has none of today's numbers yet.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in onActivate?() } }
    #endif

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(Transfer(message))
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        receive(Transfer(userInfo))
    }

    private nonisolated func receive(_ transfer: Transfer?) {
        guard let transfer else { return }
        Task { @MainActor in
            guard let context = SharedStore.linkContext else { return }
            let entry = transfer.entry(dayStartMinutes: LedgerService.profile(in: context).dayStartMinutes)
            if Self.merge(entry, deleted: transfer.deleted, in: context) { onReceive?() }
        }
    }

    #if os(iOS)
    private nonisolated func receiveList(_ context: [String: Any]) {
        guard let drinks = context["drinks"] as? [[String: Any]] else { return }
        let list = drinks.compactMap(Transfer.init)
        Task { @MainActor in onWatchList?(list) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { receiveList(context) }
    #else
    private nonisolated func receiveToday(_ context: [String: Any]) {
        guard let today = PhoneToday(context) else { return }
        Task { @MainActor in
            PhoneToday.receive(today)
            if let store = SharedStore.linkContext { LedgerService.adopt(today, in: store) }
            onReceive?()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { receiveToday(context) }
    #endif
}
