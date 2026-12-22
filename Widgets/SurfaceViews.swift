import AppIntents
import SipCore
import SwiftUI
import WidgetKit

// Surfaces outside the app (upgrade prompt 8.3, TU6.01 and TU6.02). Each view draws its own full-bleed
// background, so the widget, the Live Activity and the app's Gallery page (evidence) render the same view.
// No scene engine here: MiniWater and at most two still fish from the art pack (U-05).

/// How a surface is being drawn. Tinted and clear Home Screen styles turn the water into one tone.
struct SurfaceStyle {
    var accented: Bool

    init(_ mode: WidgetRenderingMode) { accented = mode != .fullColor }
    init(accented: Bool) { self.accented = accented }

    var water: Color? { accented ? Color.primary.opacity(0.28) : nil }
}

/// The sky above the water on light surfaces.
private let skyTop = Color(hex: 0xDDF0FF), skyBottom = Color(hex: 0xC4E5FF)
private let ink = Color(hex: 0x0B1220)

/// The water band sits in the lower part so the number above it stays on the sky (U-08).
private func band(_ progress: Double) -> Double { 0.14 + 0.38 * min(max(progress, 0), 1) }

// MARK: - Home Screen

/// Widget small · water: number over a MiniWater fill at the real level, one still fish.
struct SmallWaterSurface: View {
    let s: LedgerSnapshot
    let style: SurfaceStyle

    var body: some View {
        let level = band(s.progress)
        ZStack(alignment: .topLeading) {
            if !style.accented { LinearGradient(colors: [skyTop, skyBottom], startPoint: .top, endPoint: .bottom) }
            MiniWater(level: level, fish: [], corner: 0, track: .clear, tone: style.water)
            GeometryReader { g in
                if !style.accented, level > 0.15 {
                    Image("clown-fish").resizable().scaledToFit().frame(width: g.size.width * 0.22)
                        .position(x: g.size.width * 0.72, y: g.size.height * (1 - level * 0.35))
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Today").font(.caption.weight(.semibold)).foregroundStyle(style.accented ? .secondary : ink.opacity(0.72))
                    Text(Units.number(s.countedML, s.unit))
                        .font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(style.accented ? .primary : ink)
                        .minimumScaleFactor(0.6).lineLimit(1)
                        .contentTransition(.numericText(value: Double(s.countedML))).privacySensitive()
                        .widgetAccentable()
                }
                .padding(14)
                Text("of \(Units.amount(s.goalML, s.unit))").font(.caption2.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .offset(y: g.size.height * (1 - level) + 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today \(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit)), \(s.percent) percent")
    }
}

/// Widget small · reef: a still slice of the reef with the day's fish count. A missed day can show grey.
struct SmallReefSurface: View {
    let fish: Int
    var missed = false
    let style: SurfaceStyle

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if !style.accented { WaterFill.gradient }
            GeometryReader { g in
                Image("moon-jelly").resizable().scaledToFit().frame(width: g.size.width * 0.13)
                    .position(x: g.size.width * 0.8, y: g.size.height * 0.2).opacity(0.8)
                Image("blue-tang").resizable().scaledToFit().frame(width: g.size.width * 0.44)
                    .position(x: g.size.width * 0.55, y: g.size.height * 0.48)
                if fish > 1 {
                    Image("clown-fish").resizable().scaledToFit().frame(width: g.size.width * 0.22)
                        .position(x: g.size.width * 0.28, y: g.size.height * 0.7)
                }
            }
            .opacity(fish == 0 ? 0.35 : 1)
            Text(missed ? "One glass brings the colour back" : "\(fish) fish today")
                .font(.caption.weight(.semibold)).foregroundStyle(.white)
                .padding(14)
                .widgetAccentable()
        }
        .saturation(missed ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(missed ? "Reef, one glass brings the colour back" : "Reef, \(fish) fish today")
    }
}

/// Widget medium: number, MiniWater, percent and next sip, two interactive buttons.
struct MediumSurface: View {
    let s: LedgerSnapshot
    let style: SurfaceStyle

    var body: some View {
        // The controls sit on the water at any progress; the band still rises with the day, but stops under the number.
        let level = 0.48 + 0.04 * min(max(s.progress, 0), 1)
        ZStack(alignment: .topLeading) {
            if !style.accented { LinearGradient(colors: [skyTop, skyBottom], startPoint: .top, endPoint: .bottom) }
            MiniWater(level: level, fish: [], corner: 0, track: .clear, tone: style.water)
            GeometryReader { g in
                if !style.accented {
                    Image("golden-koi").resizable().scaledToFit().frame(width: 74)
                        .position(x: g.size.width * 0.78, y: g.size.height * 0.24)
                }
                VStack(alignment: .leading, spacing: 0) {
                    // Capped: on the smallest widget a larger line pushes the number into the wave.
                    Text("Today").font(.caption.weight(.semibold)).foregroundStyle(style.accented ? .secondary : ink.opacity(0.72))
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Units.number(s.countedML, s.unit))
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .contentTransition(.numericText(value: Double(s.countedML))).privacySensitive()
                        Text(Units.suffix(s.unit)).font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(style.accented ? .primary : ink)
                    .widgetAccentable()
                }
                .padding(.horizontal, 16).padding(.top, 12)
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(s.percent)%" + (s.nextSipText.map { " · next sip \($0)" } ?? ""))
                        .font(.caption2.weight(.semibold)).foregroundStyle(style.accented ? Color.primary : .white)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    HStack(spacing: 8) {
                        Spacer()
                        quick(.water, 250, "+\(Units.number(250, s.unit))")
                        quick(.water, 500, "+\(Units.number(500, s.unit))")
                        quick(.tea, 240, "Tea")
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
                .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
            }
        }
    }

    private func quick(_ kind: DrinkChoice, _ ml: Int, _ title: String) -> some View {
        Button(intent: QuickAddIntent(kind, ml)) {
            Text(title).font(.subheadline.weight(.bold))
                .foregroundStyle(style.accented ? Color.primary : SipColor.action)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(style.accented ? Color.primary.opacity(0.18) : .white, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add \(Units.amount(ml, s.unit)) of \(kind == .tea ? "tea" : "water")")
    }
}

/// StandBy: a large total over a wide MiniWater with next sip. Tapping adds 250 ml, as before (47).
struct StandBySurface: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let s: LedgerSnapshot
    let style: SurfaceStyle

    var body: some View {
        // Stops under the number at 100 percent.
        let level = 0.3 + 0.14 * min(max(s.progress, 0), 1)
        Button(intent: QuickAddIntent(.water, 250)) {
            ZStack(alignment: .topLeading) {
                if !style.accented { Color.black }
                MiniWater(level: level, fish: [], corner: 0, track: .clear, tone: style.water)
                GeometryReader { g in
                    // On the small square the text needs the room: the tang goes, and with large text the clownfish too.
                    let wide = g.size.width > g.size.height * 1.4
                    if !style.accented, wide || typeSize < .xLarge {
                        Image("clown-fish").resizable().scaledToFit().frame(width: g.size.height * 0.2)
                            .position(x: g.size.width * 0.5, y: g.size.height * 0.82)
                    }
                    if !style.accented, wide {
                        Image("blue-tang").resizable().scaledToFit().frame(width: g.size.height * 0.3)
                            .position(x: g.size.width * 0.7, y: g.size.height * 0.74)
                    }
                    HStack(alignment: .top) {
                        Text(Units.number(s.countedML, s.unit))
                            .font(.system(size: 64, weight: .heavy, design: .rounded)).minimumScaleFactor(0.3).lineLimit(1)
                            .layoutPriority(1)
                            .contentTransition(.numericText(value: Double(s.countedML))).privacySensitive()
                        Spacer()
                        if let next = s.nextSipText {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Next sip").font(.caption)
                                Text(next).font(.headline.weight(.bold))
                            }
                        }
                    }
                    .foregroundStyle(style.accented ? Color.primary : .white)
                    .widgetAccentable()
                    .padding(14)
                    Text("of \(Units.amount(s.goalML, s.unit)) · \(s.percent)%").font(.caption.weight(.semibold))
                        .foregroundStyle(style.accented ? Color.primary : .white)
                        .padding(.horizontal, 14)
                        .offset(y: g.size.height * (1 - level) + 10)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Today \(Units.amount(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit)). Adds \(Units.spoken(250, s.unit))")
    }
}

// MARK: - Lock Screen

/// Circular: the percent over a level fill.
struct LockCircularSurface: View {
    let s: LedgerSnapshot

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            WaveFill(level: s.progress, amplitude: 2).fill(Color.primary.opacity(0.55)).clipShape(.circle).widgetAccentable()
            Text("\(s.percent)%").font(.system(size: 15, weight: .bold, design: .rounded)).privacySensitive()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Water \(s.percent) percent of goal")
    }
}

/// Rectangular: total, goal and next sip.
struct LockRectangularSurface: View {
    let s: LedgerSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("Sip", systemImage: "drop.fill").font(.caption.weight(.semibold)).widgetAccentable()
            Text("\(Units.number(s.countedML, s.unit)) of \(Units.amount(s.goalML, s.unit))").font(.headline).privacySensitive()
            if let next = s.nextSipText { Text("Next sip \(next)").font(.caption) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Live Activity and Dynamic Island

/// Live Activity on the Lock Screen: total, percent and next sip, a progress bar, one add button.
struct LiveActivitySurface: View {
    let state: SipActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "drop.fill").font(.title3).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(SipColor.action, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if state.phase == .preRun {
                        Text("Drink before your run").font(.headline)
                        if let m = state.minutesToRun {
                            Text("\(Units.amount(state.runRemainingML, state.unit)) in the next \(m) min").font(.caption).opacity(0.72)
                        }
                    } else {
                        Text(Units.amount(state.countedML, state.unit)).font(.title3.weight(.bold))
                            .contentTransition(.numericText(value: Double(state.countedML)))
                        Text("\(state.percent)%" + (state.nextSip.map { " · next sip \($0)" } ?? "")).font(.caption).opacity(0.72)
                    }
                }
                Spacer(minLength: 8)
                Button(intent: QuickAddIntent(.water, 250)) {
                    Text("+\(Units.number(250, state.unit))").font(.subheadline.weight(.bold)).foregroundStyle(SipColor.action)
                        .padding(.horizontal, 14).padding(.vertical, 8).background(.white, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add \(Units.amount(250, state.unit)) of water")
            }
            ProgressBar(value: state.phase == .preRun
                        ? Double(min(state.runDrunkML, state.runTargetML)) / Double(max(state.runTargetML, 1))
                        : Double(min(state.countedML, state.goalML)) / Double(max(state.goalML, 1)))
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(Color(hex: 0x0B1220))
    }
}

/// Dynamic Island expanded: total, percent, bar and buttons. Snooze stays, as a third, smaller button (U-01).
struct IslandExpandedSurface: View {
    let state: SipActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(Units.amount(state.countedML, state.unit), systemImage: "drop.fill").font(.headline)
                    .labelStyle(DropLabel())
                Spacer()
                Text("\(state.percent)%").font(.headline).foregroundStyle(SipColor.accentWater)
            }
            ProgressBar(value: Double(min(state.countedML, state.goalML)) / Double(max(state.goalML, 1)))
            IslandButtons(unit: state.unit)
        }
        .foregroundStyle(.white)
    }
}

struct IslandButtons: View {
    let unit: VolumeUnit

    var body: some View {
        HStack(spacing: 8) {
            add(250)
            add(500)
            Button(intent: SnoozeNudgeIntent()) {
                Image(systemName: "bell.slash.fill").frame(width: 44, height: 40)
                    .background(.white.opacity(0.14), in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Snooze 15 minutes")
        }
        .foregroundStyle(.white)
    }

    private func add(_ ml: Int) -> some View {
        Button(intent: QuickAddIntent(.water, ml)) {
            Text("+\(Units.number(ml, unit))").font(.subheadline.weight(.bold)).frame(maxWidth: .infinity, minHeight: 40)
                .background(.white.opacity(0.14), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add \(Units.amount(ml, unit)) of water")
    }
}

private struct DropLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) { configuration.icon.foregroundStyle(SipColor.accentWater); configuration.title }
    }
}

/// A thin water bar on a dark track.
struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(SipColor.accentWater).frame(width: g.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
