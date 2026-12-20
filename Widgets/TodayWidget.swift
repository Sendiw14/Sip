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
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now.addingTimeInterval(3_600)
            let nextDayStart = tomorrow.addingTimeInterval(4 * 3_600)
            // Refresh at the next nudge so "Next sip" stays honest, else at the next day start.
            let nextNudge = entry.snapshot.nextNudge.map { calendar.startOfDay(for: .now).addingTimeInterval(Double($0.minuteOfDay) * 60 + 60) }
            completion(Timeline(entries: [entry], policy: .after(min(nextNudge ?? nextDayStart, nextDayStart))))
        }
    }

    @MainActor static func current() -> LedgerEntry {
        let snapshot = LedgerService.snapshot(in: SharedStore.shared.mainContext)
        let profile = LedgerService.profile(in: SharedStore.shared.mainContext)
        // Forecast widgets use cached weather only; the app fetches at most once an hour (11.7).
        let weather = SharedStore.defaults.data(forKey: "weatherCache").flatMap { try? JSONDecoder().decode(WeatherSnapshot.self, from: $0) }
        let forecast = weather.map { ForecastEngine.forecast(input: profile.goalInput, weather: $0) }
        return LedgerEntry(date: .now, snapshot: snapshot, forecast: forecast)
    }
}

struct SipTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SipToday", provider: LedgerProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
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

    var s: LedgerSnapshot { entry.snapshot }

    var body: some View {
        if !s.hasPlus, family != .accessoryInline {
            LockedWidget()
        } else {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: Text("Sip · \(s.percent)% · \(Units.amount(s.leftML, s.unit)) left")
            case .systemMedium: medium
            case .systemLarge: large
            default: hasBackground ? AnyView(small) : AnyView(standBy)
            }
        }
    }

    private var circular: some View {
        Gauge(value: s.progress) { Image(systemName: "drop.fill") } currentValueLabel: { Text("\(s.percent)") }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
            .privacySensitive()
            .widgetURL(DeepLink.today.url)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit))").font(.headline).privacySensitive()
            ProgressView(value: s.progress).widgetAccentable()
            if let next = s.nextSipText { Text("Next sip \(next)").font(.caption) }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Today").font(.caption.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
                Spacer()
                Text("\(s.percent)%").font(.caption.weight(.bold)).foregroundStyle(SipColor.link)
            }
            Text(Units.number(s.countedML, s.unit)).font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6).privacySensitive().contentTransition(.numericText())
            Text("of \(Units.amount(s.goalML, s.unit))").font(.caption).foregroundStyle(SipColor.textSecondary)
            Spacer(minLength: 0)
            Button(intent: QuickAddIntent(.water, 250)) {
                Label("250 ml", systemImage: "plus").font(.caption.weight(.semibold)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(SipColor.action)
        }
    }

    /// StandBy (47): big, glanceable, tap adds 250. Night mode tints red through the rendering mode.
    private var standBy: some View {
        Button(intent: QuickAddIntent(.water, 250)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Units.long(s.countedML, s.unit)).font(.system(size: 44, weight: .bold, design: .rounded)).privacySensitive()
                Text("of \(Units.long(s.goalML, s.unit))").font(.title3)
                if let next = s.nextSipText { Text("Next sip \(next)").font(.callout) }
                Text("Tap to add 250").font(.caption).opacity(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .widgetAccentable()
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
