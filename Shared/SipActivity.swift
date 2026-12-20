import ActivityKit
import Foundation
import OSLog
import SipCore

/// Live Activity for the day and a planned run (11.2). Starts only from the foreground or a user action (D-10).
struct SipActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var countedML: Int
        var goalML: Int
        var nextSip: String?
        var runDrunkML: Int
        var runTargetML: Int
        var minutesToRun: Int?
        var phase: Phase
        var unit: VolumeUnit

        enum Phase: String, Codable, Hashable { case day, preRun, running, recovery }

        var percent: Int { goalML > 0 ? countedML * 100 / goalML : 0 }
        var runRemainingML: Int { max(0, runTargetML - runDrunkML) }
    }

    var runAt: Date?
}

enum SipActivityController {
    private static let log = Logger(subsystem: "com.example.sip", category: "activity")

    static func start(_ snapshot: LedgerSnapshot, runAt: Date?, runDrunkML: Int = 0) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            log.notice("Live Activities are turned off for Sip")
            return
        }
        await endAll()
        let state = makeState(snapshot, runAt: runAt, runDrunkML: runDrunkML)
        let content = ActivityContent(state: state, staleDate: .now.addingTimeInterval(2 * 3_600))
        do {
            _ = try Activity.request(attributes: SipActivityAttributes(runAt: runAt), content: content)
        } catch {
            log.error("Live Activity did not start: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func update(_ snapshot: LedgerSnapshot) async {
        for activity in Activity<SipActivityAttributes>.activities {
            let runAt = activity.attributes.runAt
            let drunk = runAt.map { PreRunPlan(runAt: $0, now: .now, entries: snapshot.entries).drunkML } ?? 0
            let state = makeState(snapshot, runAt: runAt, runDrunkML: drunk)
            await activity.update(ActivityContent(state: state, staleDate: .now.addingTimeInterval(2 * 3_600)))
        }
    }

    static func endAll() async {
        for activity in Activity<SipActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    static var isRunning: Bool { !Activity<SipActivityAttributes>.activities.isEmpty }

    static func makeState(_ s: LedgerSnapshot, runAt: Date?, runDrunkML: Int) -> SipActivityAttributes.ContentState {
        let minutes = runAt.map { Int($0.timeIntervalSince(s.now) / 60) }
        let phase: SipActivityAttributes.ContentState.Phase
        if let m = minutes { phase = m > 0 ? .preRun : (m > -90 ? .running : .recovery) } else { phase = .day }
        return .init(countedML: s.countedML, goalML: s.goalML, nextSip: s.nextSipText, runDrunkML: runDrunkML,
                     runTargetML: PreRunPlan.targetML.value, minutesToRun: minutes.map { max(0, $0) }, phase: phase, unit: s.unit)
    }
}
