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
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(hex: 0x7CC0FF), Color(hex: 0x0B57D0)], startPoint: .top, endPoint: .bottom)
                }
                .widgetURL(DeepLink.reef.url)
        }
        .configurationDisplayName("Reef")
        .description("Fish for today and your reef.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ReefWidgetView: View {
    let entry: ReefEntry
    var missed: Bool { entry.showMissedDay && entry.snapshot.countedML == 0 }

    var body: some View {
        if !entry.snapshot.hasPlus {
            LockedWidget()
        } else {
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    var c = ctx
                    for i in 0..<max(1, min(entry.snapshot.fish, 8)) {
                        var rng = SeededRandom(seed: UInt64(i * 31 + 7))
                        let species = ReefCatalog.species[i % ReefCatalog.species.count]
                        ReefArt.drawFish(species, in: &c, at: CGPoint(x: rng.range(0.15, 0.85) * size.width, y: rng.range(0.45, 0.85) * size.height),
                                         length: 26, facingRight: i % 2 == 0, wag: 0, silhouette: entry.snapshot.fish == 0)
                    }
                    ReefArt.drawCoral(seed: 3, in: &c, base: CGPoint(x: size.width * 0.8, y: size.height),
                                      height: size.height * 0.45, sway: 0, colorHex: 0xFF7A8C)
                }
                .saturation(missed ? 0 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(missed ? "One glass brings the colour back" : "\(entry.snapshot.fish) fish today")
                        .font(.caption.weight(.semibold)).foregroundStyle(.white)
                }
            }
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
