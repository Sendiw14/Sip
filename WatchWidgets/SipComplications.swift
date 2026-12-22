import SipCore
import SwiftData
import SwiftUI
import WidgetKit

/// Watch complications: the day's ring from the Watch's own store and the phone's last numbers, as in the Watch app.
@main
struct SipWatchWidgets: WidgetBundle {
    var body: some Widget { SipComplication() }
}

struct RingEntry: TimelineEntry {
    let date: Date
    let countedML: Int
    let goalML: Int
    var unit = VolumeUnit.ml
    var progress: Double { goalML > 0 ? min(1, Double(countedML) / Double(goalML)) : 0 }
}

struct RingProvider: TimelineProvider {
    func placeholder(in context: Context) -> RingEntry { RingEntry(date: .now, countedML: 1_450, goalML: 2_500) }
    func getSnapshot(in context: Context, completion: @escaping (RingEntry) -> Void) { completion(current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<RingEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .after(.now.addingTimeInterval(30 * 60))))
    }

    private func current() -> RingEntry {
        MainActor.assumeIsolated {
            guard let container = try? SharedStore.makeContainer(inMemory: false) else { return RingEntry(date: .now, countedML: 0, goalML: 0) }
            let s = LedgerService.snapshot(in: container.mainContext, phone: PhoneToday.stored)
            return RingEntry(date: .now, countedML: s.countedML, goalML: s.goalML, unit: s.unit)
        }
    }
}

struct SipComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SipComplication", provider: RingProvider()) { entry in
            ComplicationView(entry: entry).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Sip")
        .description("Today's water.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: RingEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(Units.number(entry.countedML, entry.unit)) of \(Units.amount(entry.goalML, entry.unit))")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("Sip").font(.headline)
                Text(Units.amount(entry.countedML, entry.unit))
                Gauge(value: entry.progress) { EmptyView() }.gaugeStyle(.accessoryLinear)
            }
        case .accessoryCorner:
            Image(systemName: "drop.fill")
                .widgetLabel { Gauge(value: entry.progress) { Text("Sip") } }
        default:
            // 8.3: a circular level fill with the percent.
            ZStack {
                AccessoryWidgetBackground()
                WaveFill(level: entry.progress, amplitude: 2).fill(Color.primary.opacity(0.6)).clipShape(.circle).widgetAccentable()
                Text("\(Int(entry.progress * 100))").font(.system(size: 17, weight: .heavy, design: .rounded))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Water \(Int(entry.progress * 100)) percent of goal")
        }
    }
}
