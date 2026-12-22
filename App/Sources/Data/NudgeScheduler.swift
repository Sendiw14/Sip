import Foundation
import SipCore
import UserNotifications

/// Local reminders from `ReminderPlanner` (section 11.6): a rolling window of today and tomorrow,
/// replanned after every log. Actions "+250 ml", "+500 ml" and "Snooze" run without opening the app.
/// Identifiers are `nudge.<dayKey>.<slot>`; nothing is time-sensitive.
@MainActor
final class NudgeScheduler {
    static let category = "nudge"
    static let streakCategory = "streak"
    static let recapCategory = "recap"
    static let add250 = "nudge.add250"
    static let add500 = "nudge.add500"
    static let snooze = "nudge.snooze"

    private let center = UNUserNotificationCenter.current()
    private var planning: Task<Void, Never>?

    func registerCategories() {
        let actions = [
            UNNotificationAction(identifier: Self.add250, title: "+250 ml"),
            UNNotificationAction(identifier: Self.add500, title: "+500 ml"),
            UNNotificationAction(identifier: Self.snooze, title: "Snooze"),
        ]
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.category, actions: actions, intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.streakCategory, actions: [actions[1]], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.recapCategory, actions: [], intentIdentifiers: []),
        ])
    }

    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func status() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    /// Nudges delivered today, for "Today: 2 of 6 nudges sent" (76).
    func deliveredToday(now: Date, timeZone: TimeZone) async -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return await center.deliveredNotifications()
            .filter { $0.request.identifier.hasPrefix("nudge.") && calendar.isDate($0.date, inSameDayAs: now) }.count
    }

    func replan(profile: Profile, goalML: Int, countedToday: Int, minuteOfDay: Int, now: Date, timeZone: TimeZone,
                paused: Bool, streak: Int, streakNeeded: Int, runAtMinute: Int?, preRunRemaining: Int?) {
        let settings = profile.reminders
        let unit = profile.volumeUnit
        // One plan at a time, and only the newest: an older one finishing late would bring back old numbers.
        let previous = planning
        previous?.cancel()
        planning = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            let goalDone = countedToday >= goalML
            // A snoozed reminder outlives a new plan, unless reminders are off, paused or done for today.
            let keepsSnooze = settings.enabled && !paused && !(goalDone && settings.quietAfterGoal)
            let pending = await center.pendingNotificationRequests().map(\.identifier)
                .filter { $0.hasPrefix("nudge.") || $0.hasPrefix("streak.") || $0.hasPrefix("recap.") }
                .filter { $0 != Self.snooze || !keepsSnooze }
            center.removePendingNotificationRequests(withIdentifiers: pending)
            guard settings.enabled, await status() == .authorized else { return }

            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            let startOfToday = calendar.startOfDay(for: now)
            let todayKey = DayBucketing.dayKey(for: now, timeZone: timeZone, dayStartMinutes: profile.dayStartMinutes)
            var requests: [UNNotificationRequest] = []

            if !paused, !(goalDone && settings.quietAfterGoal) {
                let plan = ReminderPlanner.due(ReminderPlanner.plan(settings, goalML: goalML, runAtMinute: runAtMinute),
                                               countedML: countedToday, goalML: goalML, settings: settings)
                    .filter { $0.minuteOfDay > minuteOfDay && !($0.reason == "Before your run" && preRunRemaining == 0) }
                for (i, nudge) in plan.enumerated() {
                    let left = max(0, goalML - countedToday)
                    let ml = min(nudge.suggestedML, max(left, 150))
                    var title = nudge.reason == "Last sip" ? "Last sip of the day" : "Time for a sip"
                    var body = "Today \(Units.amount(countedToday, unit)) of \(Units.amount(goalML, unit)). \(Units.amount(ml, unit)) keeps you on pace."
                    if nudge.reason == "Before your run", let remaining = preRunRemaining {
                        title = "Top up before your run"
                        body = "Your run starts soon. \(Units.amount(remaining, unit)) now helps."
                    } else if nudge.reason == "Recovery" {
                        title = "Recovery sip"
                        body = "Nice run. A bottle in the next hour helps you recover."
                    }
                    requests.append(request(id: "nudge.\(todayKey).\(i)", at: startOfToday.addingTimeInterval(Double(nudge.minuteOfDay) * 60),
                                            title: title, body: body, category: Self.category, thread: todayKey, calendar: calendar))
                }
                // D-06: one neutral message, only with a streak of 3+, sent 90 to 15 minutes before quiet hours.
                let riskMinute = settings.quietFromMinutes - 20
                if settings.streakRiskOn, streak >= 3, streakNeeded > 0, riskMinute > minuteOfDay {
                    requests.append(request(id: "streak.\(todayKey)", at: startOfToday.addingTimeInterval(Double(riskMinute) * 60),
                                            title: "Your \(streak)-day streak is close",
                                            body: "\(Units.amount(streakNeeded, unit)) keeps it going tonight.",
                                            category: Self.streakCategory, thread: todayKey, calendar: calendar))
                }
            }
            if let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) {
                let tomorrowKey = DayBucketing.key(todayKey, addingDays: 1)
                let plan = ReminderPlanner.due(ReminderPlanner.plan(settings, goalML: goalML), countedML: 0, goalML: goalML, settings: settings)
                for (i, nudge) in plan.enumerated() {
                    let body = i == 0 ? "Start the day with a glass." : "A glass now keeps your day on pace."
                    requests.append(request(id: "nudge.\(tomorrowKey).\(i)", at: startOfTomorrow.addingTimeInterval(Double(nudge.minuteOfDay) * 60),
                                            title: i == 0 ? "Wake-up glass" : "Time for a sip", body: body,
                                            category: Self.category, thread: tomorrowKey, calendar: calendar))
                }
                // Weekly recap on Monday morning (07), opt-in.
                if settings.recapOn, DayBucketing.weekday(of: tomorrowKey) == 2 {
                    requests.append(request(id: "recap.\(tomorrowKey)", at: startOfTomorrow.addingTimeInterval(Double(settings.wakeMinutes + 30) * 60),
                                            title: "Your week in water", body: "Your weekly recap is ready.",
                                            category: Self.recapCategory, thread: "recap", calendar: calendar))
                }
            }
            // iOS keeps at most 64 pending requests.
            for r in requests.prefix(60) where !Task.isCancelled { try? await center.add(r) }
        }
    }

    func snooze(minutes: Int = 30) {
        let content = UNMutableNotificationContent()
        content.title = "Time for a sip"
        content.body = "Your snoozed reminder."
        content.categoryIdentifier = Self.category
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(minutes) * 60, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.snooze, content: content, trigger: trigger))
    }

    private func request(id: String, at date: Date, title: String, body: String, category: String, thread: String,
                         calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = category
        content.threadIdentifier = thread
        content.sound = .default
        content.interruptionLevel = .active
        content.userInfo = ["link": category == Self.streakCategory ? DeepLink.streak.rawValue
                            : category == Self.recapCategory ? "recap" : DeepLink.today.rawValue]
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return UNNotificationRequest(identifier: id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }
}
