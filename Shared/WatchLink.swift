import Foundation
import SipCore
import SwiftData
import WatchConnectivity

/// Phone and Watch keep their own stores and exchange drinks by id, so a drink is never counted twice (77).
/// The Watch sends each drink it logs; the phone sends today's goal and total back for the ring.
@MainActor
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    /// Latest goal and total from the phone, shown on the Watch when it has them.
    private(set) var phoneGoalML: Int?
    private(set) var phoneCountedML: Int?
    private(set) var phoneDayKey: String?
    var onReceive: (() -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Watch: send a drink to the phone. A live message lands at once when the phone app is reachable;
    /// the queued `transferUserInfo` survives the phone being away. Both may arrive; `merge` keeps one.
    func send(_ entry: DrinkEntry) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let payload = Self.encode(entry)
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        WCSession.default.transferUserInfo(payload)
    }

    /// Phone: tell the Watch today's numbers. Only the latest context is kept, which is what the ring needs.
    func sendToday(goalML: Int, countedML: Int, dayKey: String) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        #if os(iOS)
        guard WCSession.default.isWatchAppInstalled else { return }
        #endif
        try? WCSession.default.updateApplicationContext(["goalML": goalML, "countedML": countedML, "dayKey": dayKey])
    }

    /// Inserts a drink from the other device unless its id is already stored. Returns true when it was new.
    @discardableResult
    static func merge(_ entry: DrinkEntry, in context: ModelContext, now: Date = .now) -> Bool {
        let id = entry.id
        let existing = FetchDescriptor<DrinkEntryRecord>(predicate: #Predicate { $0.id == id })
        if let count = try? context.fetchCount(existing), count > 0 { return false }
        context.insert(DrinkEntryRecord(entry, now: now))
        try? context.save()
        return true
    }

    static func encode(_ e: DrinkEntry) -> [String: Any] {
        ["id": e.id.uuidString, "kind": e.kind.rawValue, "volumeML": e.volumeML, "factor": e.factorPercent,
         "loggedAt": e.loggedAt.timeIntervalSince1970, "tz": e.tzID]
    }

    /// The validated fields of one transferred drink, checked before it crosses actors.
    struct Transfer: Sendable {
        let id: UUID, kind: DrinkKind, volumeML: Int, factor: Int?, loggedAt: Date, tz: TimeZone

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
        }

        func entry(dayStartMinutes: Int) -> DrinkEntry {
            DrinkEntry(id: id, kind: kind, volumeML: volumeML, factorPercent: factor, loggedAt: loggedAt,
                       timeZone: tz, dayStartMinutes: dayStartMinutes, source: .watch)
        }
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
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
            if Self.merge(entry, in: context) { onReceive?() }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        let goal = context["goalML"] as? Int, counted = context["countedML"] as? Int, day = context["dayKey"] as? String
        Task { @MainActor in
            phoneGoalML = goal
            phoneCountedML = counted
            phoneDayKey = day
            onReceive?()
        }
    }
}
