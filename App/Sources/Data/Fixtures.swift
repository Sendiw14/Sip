import Foundation
import SipCore

/// Sample data for `-SipFixture figmaDay` (16.5). Never used by a normal launch.
@MainActor
enum Fixtures {
    /// Daily counted litres from 15 Nov to 12 Dec 2026; 30 Nov is a light day, so today's streak is 12.
    static let pastLitres: [Double] = [
        2.6, 2.5, 2.7, 2.1, 2.55, 2.6, 2.5, 2.8, 2.3, 2.5, 2.6, 2.65, 2.2, 2.5, 2.7, 1.1,
        2.6, 2.4, 2.1, 2.5, 2.7, 2.2, 2.3, 2.55, 2.45, 2.0, 2.6, 2.5,
    ]
    static let times = [(7, 30), (10, 15), (12, 40), (15, 0), (18, 30), (20, 30)]

    /// Named fixtures for screens and states (16.5).
    static func seed(_ name: String, into model: AppModel) {
        switch name {
        case "newUser":
            var profile = Profile()
            profile.displayName = "Sam"
            profile.onboardingDone = true
            profile.createdAt = model.now
            model.seed([], profile: profile)
        case "lightDay":
            seedFigmaHistory(into: model, lightToday: true)
        case "heatDay":
            seedFigmaHistory(into: model) { $0.weatherOn = true }
        case "safety":
            seedFigmaHistory(into: model)
            let tz = model.timeZone
            for (minutesAgo, ml) in [(120, 1_500), (80, 1_500), (20, 1_200)] {
                model.seedExtra(DrinkEntry(kind: .water, volumeML: ml, loggedAt: model.now.addingTimeInterval(Double(-minutesAgo) * 60),
                                           timeZone: tz, dayStartMinutes: 240))
            }
            model.moment = .safety
        default:
            seedFigmaHistory(into: model)
        }
    }

    static func seedFigmaHistory(into model: AppModel, lightToday: Bool = false, adjust: (inout Profile) -> Void = { _ in }) {
        let tz = model.timeZone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        func at(_ day: Date, _ h: Int, _ m: Int) -> Date {
            calendar.date(bySettingHour: h, minute: m, second: 0, of: day) ?? day
        }
        guard let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13)) else { return }
        var profile = Profile()
        profile.displayName = "Sam"
        profile.onboardingDone = true
        profile.createdAt = calendar.date(byAdding: .day, value: -28, to: today) ?? today
        profile.reminders.enabled = false
        // The figma fixture shows a 12-day streak with a freeze still banked (24: "1 left").
        profile.autoFreeze = lightToday
        adjust(&profile)
        let start = profile.dayStartMinutes

        var entries: [DrinkEntry] = []
        for (i, litres) in pastLitres.enumerated() {
            guard let day = calendar.date(byAdding: .day, value: i - pastLitres.count, to: today) else { continue }
            let total = Int(litres * 1_000)
            let n = min(max(Int((Double(total) / 450).rounded()), 3), 6)
            var remaining = total
            var slots = Array(times.prefix(n))
            if i % 2 == 1, let first = slots.first {
                entries.append(DrinkEntry(kind: .coffee, volumeML: 180, loggedAt: at(day, first.0, first.1 + 10),
                                          timeZone: tz, dayStartMinutes: start))
                remaining -= 144
                if slots.count > 3 { slots.removeFirst() }
            }
            let base = remaining / slots.count / 10 * 10
            for (j, slot) in slots.enumerated() {
                let ml = j == slots.count - 1 ? remaining - base * (slots.count - 1) : base
                entries.append(DrinkEntry(kind: j % 3 == 2 ? .sparkling : .water, volumeML: ml,
                                          loggedAt: at(day, slot.0, slot.1), timeZone: tz, dayStartMinutes: start))
            }
        }
        // Today (18): six drinks whose counted amounts sum to 1,450 ml (C-06).
        let todays: [(DrinkKind, Int, Int, Int, String?)] = [
            (.water, 250, 7, 5, "Right after waking"), (.coffee, 180, 8, 40, nil), (.water, 300, 10, 15, nil),
            (.tea, 240, 13, 0, "With lunch"), (.water, 270, 15, 10, nil), (.sparkling, 270, 16, 5, "Can"),
        ]
        for (kind, ml, h, m, note) in todays {
            // lightDay: 13 Dec ends at 1,450 ml (58%) and the clock moves to the next morning.
            entries.append(DrinkEntry(kind: kind, volumeML: ml, loggedAt: at(today, h, m), timeZone: tz,
                                      dayStartMinutes: start, note: note))
        }
        model.seed(entries, profile: profile)
        // 77, opened by `-SipOpen watchDiffers`: two drinks only the Watch has.
        model.watchListed([(DrinkKind.water, 250, 11, 20), (.tea, 240, 14, 10)].compactMap { kind, ml, h, m in
            WatchLink.Transfer(WatchLink.encode(DrinkEntry(kind: kind, volumeML: ml, loggedAt: at(today, h, m), timeZone: tz, dayStartMinutes: start)))
        })
    }
}
