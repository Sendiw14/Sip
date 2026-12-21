import AppIntents
import SipCore
import SwiftUI
import WidgetKit

struct ReefWidgetConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Reef"
    @Parameter(title: "Show a missed day", default: false) var showMissedDay: Bool
}

struct ReefEntry: TimelineEntry {
    let date: Date
    let snapshot: LedgerSnapshot
    let showMissedDay: Bool
}

struct ReefProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ReefEntry { ReefEntry(date: .now, snapshot: .placeholder, showMissedDay: false) }
    func snapshot(for configuration: ReefWidgetConfig, in context: Context) async -> ReefEntry {
        context.isPreview ? placeholder(in: context) : await entry(configuration)
    }
    func timeline(for configuration: ReefWidgetConfig, in context: Context) async -> Timeline<ReefEntry> {
        Timeline(entries: [await entry(configuration)], policy: .after(.now.addingTimeInterval(3 * 3_600)))
    }
    @MainActor func entry(_ c: ReefWidgetConfig) -> ReefEntry {
        ReefEntry(date: .now, snapshot: LedgerService.snapshot(in: SharedStore.shared.mainContext), showMissedDay: c.showMissedDay)
    }
}

struct SipReefWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SipReef", intent: ReefWidgetConfig.self, provider: ReefProvider()) { entry in
            ReefWidgetView(entry: entry)
                .containerBackground(for: .widget) { ReefBackground() }
                .widgetURL(DeepLink.reef.url)
        }
        .contentMarginsDisabled()
        .configurationDisplayName("Reef")
        .description("Fish for today and your reef.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ReefWidgetView: View {
    let entry: ReefEntry
    @Environment(\.widgetRenderingMode) private var mode
    var missed: Bool { entry.showMissedDay && entry.snapshot.countedML == 0 }

    var body: some View {
        if !entry.snapshot.hasPlus {
            LockedWidget()
        } else {
            SmallReefSurface(fish: entry.snapshot.fish, missed: missed, style: SurfaceStyle(mode))
        }
    }
}

struct SipForecastWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SipForecast", provider: LedgerProvider()) { entry in
            ForecastWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
                .widgetURL(DeepLink.forecast.url)
        }
        .configurationDisplayName("Thirst forecast")
        .description("When you will need water most today.")
        .supportedFamilies([.systemMedium])
    }
}

struct ForecastWidgetView: View {
    let entry: LedgerEntry

    var body: some View {
        if !entry.snapshot.hasPlus {
            LockedWidget()
        } else if let f = entry.forecast {
            VStack(alignment: .leading, spacing: 4) {
                Text("Thirst forecast").font(.caption.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
                Text("\(Units.amount(f.goalML, entry.snapshot.unit)) today").font(.title3.weight(.bold))
                Text("Peak at \(LedgerSnapshot.clock(f.peakHour * 60)), \(Int(f.peakTempC.rounded()))°").font(.callout)
                HStack(alignment: .bottom, spacing: 2) {
                    let peak = f.hourlyML.map(\.ml).max() ?? 1
                    ForEach(f.hourlyML, id: \.hour) { h in
                        Capsule().fill(h.hour == f.peakHour ? SipColor.warmth : SipColor.accentWater)
                            .frame(height: max(3, 30 * CGFloat(h.ml) / CGFloat(peak)))
                    }
                }
                Text("Weather").font(.caption2).foregroundStyle(SipColor.textSecondary)
            }
        } else {
            Text("Turn on weather in Sip to see your forecast.").font(.callout)
        }
    }
}

/// Full-colour water behind the reef; clear in tinted and clear styles, like WidgetBackground.
struct ReefBackground: View {
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        if mode == .fullColor { WaterFill.gradient } else { Color.clear }
    }
}
