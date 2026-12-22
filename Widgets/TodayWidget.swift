import AppIntents
import SipCore
import SwiftUI
import WidgetKit

struct LedgerEntry: TimelineEntry {
    let date: Date
    let snapshot: LedgerSnapshot
    var forecast: ForecastEngine.Forecast?
}

/// One timeline for every Sip widget (11.1): read from the App Group store, end at the next day start.
struct LedgerProvider: TimelineProvider {
    func placeholder(in context: Context) -> LedgerEntry { LedgerEntry(date: .now, snapshot: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (LedgerEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { @MainActor in completion(Self.current()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<LedgerEntry>) -> Void) {
        Task { @MainActor in
            let entry = Self.current()
            var calendar = Calendar.current
            calendar.timeZone = .current
            let dayStart = LedgerService.profile(in: SharedStore.shared.mainContext).dayStartMinutes
            let nextDayStart = calendar.nextDate(after: .now, matching: DateComponents(hour: dayStart / 60, minute: dayStart % 60),
                                                 matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3_600)
            // Refresh at the next nudge so "Next sip" stays honest, else at the next day start.
            let nextNudge = entry.snapshot.nextNudge.map { calendar.startOfDay(for: .now).addingTimeInterval(Double($0.minuteOfDay) * 60 + 60) }
            completion(Timeline(entries: [entry], policy: .after(min(nextNudge ?? nextDayStart, nextDayStart))))
        }
    }

    @MainActor static func current() -> LedgerEntry {
        let snapshot = LedgerService.snapshot(in: SharedStore.shared.mainContext)
        let profile = LedgerService.profile(in: SharedStore.shared.mainContext)
        // Forecast widgets use cached weather only; the app fetches at most once an hour (11.7).
        let today = DayBucketing.dayKey(for: .now, timeZone: .current, dayStartMinutes: profile.dayStartMinutes)
        let weather = profile.weatherOn ? SharedStore.cachedWeather(on: today) : nil
        let forecast = weather.map { ForecastEngine.forecast(input: LedgerService.goalInput(profile, dayKey: today), weather: $0) }
        return LedgerEntry(date: .now, snapshot: snapshot, forecast: forecast)
    }
}

struct SipTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SipToday", provider: LedgerProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        // The water surfaces run edge to edge (8.3). Lock Screen families have no content margins on iOS anyway.
        .contentMarginsDisabled()
        .configurationDisplayName("Sip")
        .description("Today's water, next sip and quick add.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WidgetBackground: View {
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        if mode == .fullColor {
            LinearGradient(colors: [SipColor.surface, SipColor.surfaceRaised], startPoint: .top, endPoint: .bottom)
        } else {
            Color.clear
        }
    }
}

struct TodayWidgetView: View {
    let entry: LedgerEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var hasBackground
    @Environment(\.widgetRenderingMode) private var mode

    var s: LedgerSnapshot { entry.snapshot }

    var body: some View {
        if !s.hasPlus, family != .accessoryInline {
            LockedWidget().padding()
        } else {
            switch family {
            case .accessoryCircular: LockCircularSurface(s: s).widgetURL(DeepLink.today.url)
            case .accessoryRectangular: LockRectangularSurface(s: s)
            case .accessoryInline: Text("Sip · \(s.percent)% · \(Units.amount(s.leftML, s.unit)) left")
            case .systemMedium: MediumSurface(s: s, style: SurfaceStyle(mode))
            case .systemLarge: large.padding()
            default: hasBackground ? AnyView(SmallWaterSurface(s: s, style: SurfaceStyle(mode))) : AnyView(StandBySurface(s: s, style: SurfaceStyle(mode)))
            }
        }
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Today").font(.caption.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
                Text(Units.amount(s.countedML, s.unit)).font(.system(size: 28, weight: .bold, design: .rounded)).privacySensitive()
                ProgressView(value: s.progress).tint(SipColor.accentWater)
                Text("\(s.percent)% · \(Units.amount(s.leftML, s.unit)) left").font(.caption).foregroundStyle(SipColor.textSecondary)
                if let next = s.nextSipText { Text("Next sip \(next)").font(.caption.weight(.medium)) }
            }
            VStack(spacing: 6) {
                quick("+ 250", .water, 250)
                quick("+ 500", .water, 500)
                quick("Tea", .tea, 240)
            }
            .frame(width: 92)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            medium.frame(height: 130)
            Divider()
            Text("Today's sips").font(.caption.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
            ForEach(s.entries.suffix(5).reversed(), id: \.id) { e in
                HStack {
                    Image(systemName: e.kind.symbolName).foregroundStyle(SipColor.accentWater).frame(width: 18)
                    Text(e.kind.displayName).font(.callout)
                    Text(e.loggedAt.formatted(date: .omitted, time: .shortened)).font(.caption).foregroundStyle(SipColor.textSecondary)
                    Spacer()
                    Text(Units.amount(e.volumeML, s.unit)).font(.callout.weight(.medium))
                }
            }
            if s.entries.isEmpty { Text("Your first sip awaits.").font(.callout).foregroundStyle(SipColor.textSecondary) }
            Spacer(minLength: 0)
            Button(intent: UndoLastLogIntent()) {
                Label("Undo last", systemImage: "arrow.uturn.backward").font(.caption)
            }
            .buttonStyle(.bordered)
            .disabled(s.entries.isEmpty)
        }
    }

    private func quick(_ title: String, _ kind: DrinkChoice, _ ml: Int) -> some View {
        Button(intent: QuickAddIntent(kind, ml)) {
            Text(title).font(.caption.weight(.semibold)).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(kind == .water ? SipColor.action : SipColor.accentWater)
    }
}

/// D-03: widgets are Plus; a locked widget says so and opens the paywall, never blank.
struct LockedWidget: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "lock.fill").foregroundStyle(SipColor.link)
            Text("Widgets are part of Sip Plus").font(.caption.weight(.semibold))
            Text("Tap to see Plus").font(.caption2).foregroundStyle(SipColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(DeepLink.paywall.url)
    }
}
