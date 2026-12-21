import SipCore
import SwiftUI

// Sip 2.0 components (upgrade prompt 5.5) that sit on the scene or show water.

/// Icon tile: the accent at 14 percent (20 in dark) behind the symbol at full strength, radius 12.
struct IconTile: View {
    let symbol: String
    var accent: Color = SipColor.action
    var size: CGFloat = SipSize.iconTile
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: size, height: size)
            .background(accent.opacity(scheme == .dark ? 0.20 : 0.14), in: .rect(cornerRadius: size >= SipSize.iconTile ? SipRadius.iconTile : SipRadius.iconTileSmall))
            .accessibilityHidden(true)
    }
}

/// Today's hero: Rounded Heavy 104 number with the unit beside it and a contact shadow on the water.
/// Shrinks to fit its width before wrapping (never under 60 percent), then the unit moves under it (9.4).
struct HeroNumber: View {
    let value: Int
    let unit: String
    /// The shown number when it is not `value` in millilitres (ounces, glasses left).
    var text: String?
    /// Ink above the water, white once the water covers the middle of the number (6.3).
    var onWater = false
    var shadowOpacity: Double = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The number shrinks to fit beside its unit; at accessibility sizes the unit moves under it.
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) { number; unitText }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) { number.layoutPriority(1); unitText.fixedSize() }
            }
        }
        .foregroundStyle(onWater ? Color.white : SipColor.ink)
        .background(alignment: .bottom) {
            Ellipse().fill(SipColor.abyss.opacity(0.18 * shadowOpacity))
                .frame(height: 10).blur(radius: 6).offset(y: 8).accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var number: some View {
        Text(text ?? value.formatted())
            .sipText(.heroNumber)
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(value)))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private var unitText: some View { Text(unit).sipText(.heroUnit) }
}

/// "58%" in Sip Blue Bold 17 and "1,050 ml to go" in body; at zero "Fresh day" and the goal.
struct HeroLabel: View {
    let percent: Int
    let remaining: String
    let goal: String
    var onWater = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if percent == 0 {
                Text("Fresh day").sipText(.button).foregroundStyle(onWater ? .white : SipColor.action)
                Text("Goal \(goal)").sipText(.body).foregroundStyle(onWater ? .white.opacity(0.85) : SipColor.textSecondary)
            } else {
                Text("\(percent)%").sipText(.button).monospacedDigit().foregroundStyle(onWater ? .white : SipColor.action)
                    .contentTransition(.numericText(value: Double(percent)))
                Text("\(remaining) to go").sipText(.body).foregroundStyle(onWater ? .white.opacity(0.85) : SipColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Pace chip: white at 85 percent, an 8 pt dot (mint on pace, sun for hot day and quiet states), Semibold 13.
struct PaceChip: View {
    enum Tone { case onPace, warm }
    let text: String
    var tone: Tone = .onPace

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tone == .onPace ? SipColor.success : SipColor.warmth).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(text).sipText(.tag).foregroundStyle(SipColor.ink)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: SipSize.paceChipHeight)
        // Opaque: over moving water a translucent chip let the scene lower the text contrast.
        .background(.white, in: .capsule)
    }
}

/// Dashed goal line at the goal height with "Goal · 2,500 ml" right-aligned above it.
struct GoalLine: View {
    let label: String
    /// Ink on day skies, white at night (lighting decides).
    var color: Color = SipColor.ink.opacity(0.55)

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(label).sipText(.goalLabel).foregroundStyle(color)
            Line().stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])).frame(height: 1.5)
                .accessibilityHidden(true)
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// Quick add: 118 by 58, amount over label. `glass.lightSolid`; the Other button is `glass.dark`.
struct QuickAddButton: View {
    let amount: String
    let label: String
    var dark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(amount).sipText(.quickAdd).monospacedDigit().foregroundStyle(dark ? Color.white : SipColor.action)
                // Ink at 62 percent `[Figma2]`; Sip Blue at 75 percent measured 3.85:1.
                Text(label).sipText(.caption).foregroundStyle(dark ? Color.white.opacity(0.85) : SipColor.ink.opacity(0.62))
            }
            .frame(maxWidth: .infinity, minHeight: SipSize.quickAdd.height)
            .contentShape(.rect(cornerRadius: SipRadius.quickAdd))
        }
        .buttonStyle(.plain)
        .sipGlass(dark ? .dark : .lightSolid, in: .rect(cornerRadius: SipRadius.quickAdd), interactive: true)
    }
}

/// Glass card: radius 24, icon tile, title, subtitle, chevron (next sip, light day, first glass).
struct GlassCard: View {
    let symbol: String
    let title: String
    var subtitle: String?
    var recipe: SipGlass = .light
    var showsChevron = true

    var body: some View {
        HStack(spacing: SipSpace.m) {
            IconTile(symbol: symbol, accent: recipe == .dark ? .white : SipColor.action)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).sipText(.rowTitle)
                if let subtitle { Text(subtitle).sipText(.footnote) }
            }
            .foregroundStyle(recipe.foreground)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(recipe.foreground.opacity(0.6))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(minHeight: 62)
        .sipGlass(recipe, in: .rect(cornerRadius: SipRadius.glassCard))
        .accessibilityElement(children: .combine)
    }
}

/// Glass chip and scene tag: a capsule on `glass.light` or `glass.dark` (reef chip, species tag, offline line).
struct GlassChip: View {
    let text: String
    var symbol: String?
    var recipe: SipGlass = .light

    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            Text(text).sipText(.tag)
        }
        .foregroundStyle(recipe.foreground)
        .padding(.horizontal, 12)
        .frame(minHeight: 30)
        .background(recipe == .dark ? GlassCapsuleButtonStyle.tint : .clear, in: .capsule)
        .sipGlass(recipe, in: .capsule)
    }
}

/// Log sheet preset: selected `selectedTint` with Sip Blue text, height 42, radius 21.
struct SipPreset: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Four to a row: the title shrinks a little rather than truncate.
            Text(title).sipText(.chip).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(selected ? SipColor.link : SipColor.textPrimary)
                .padding(.horizontal, SipSpace.s)
                .frame(maxWidth: .infinity, minHeight: max(SipSize.presetHeight, 44))
                .background(selected ? SipColor.selectedTint : SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.preset))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// White list card, radius 22, holding `SipRow`s with dividers.
struct ListCard<Content: View>: View {
    /// White on grouped screens; card soft on the plain backdrop (S0403, S0408).
    var fill: Color = SipColor.card
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 14).padding(.vertical, 4)
            .background(fill, in: .rect(cornerRadius: SipRadius.listCard))
    }
}

/// The water gradient used by columns and mini water `[Figma2]` waterBody.
enum WaterFill {
    static let gradient = LinearGradient(
        stops: [.init(color: Color(hex: 0x58CBF8), location: 0), .init(color: Color(hex: 0x2496F0), location: 0.30),
                .init(color: Color(hex: 0x1259C3), location: 0.68), .init(color: Color(hex: 0x0A2F7A), location: 1)],
        startPoint: .top, endPoint: .bottom)
}

/// A still wave-topped fill, 0 to 1, clipped by its container.
struct WaveFill: Shape {
    var level: Double
    var amplitude: CGFloat = 3

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - rect.height * min(max(level, 0), 1)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: top))
        let steps = 24
        for i in 0...steps {
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(steps)
            p.addLine(to: CGPoint(x: x, y: top + sin(CGFloat(i) / CGFloat(steps) * 2 * .pi) * amplitude))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Insights and recap column: track ink at 5 percent, the water gradient with a wave top.
struct WaterColumn: View {
    let level: Double
    var corner: CGFloat = 12

    var body: some View {
        ZStack(alignment: .bottom) {
            SipColor.textPrimary.opacity(0.05)
            WaveFill(level: level, amplitude: 2).fill(WaterFill.gradient)
        }
        .clipShape(.rect(cornerRadius: corner))
        .accessibilityHidden(true)
    }
}

/// Small still water with a wave top and one or two still fish (Duo glasses, share card; widgets get their own copy in U6).
struct MiniWater: View {
    let level: Double
    var fish: [String] = ["clown-fish"]
    var corner: CGFloat = SipRadius.listCard

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                SipColor.textPrimary.opacity(0.05)
                WaveFill(level: level).fill(WaterFill.gradient)
                ForEach(Array(fish.prefix(2).enumerated()), id: \.offset) { i, name in
                    Image(name).resizable().scaledToFit()
                        .frame(width: proxy.size.width * (i == 0 ? 0.36 : 0.26))
                        .position(x: proxy.size.width * (i == 0 ? 0.42 : 0.7),
                                  y: proxy.size.height * (1 - level * (i == 0 ? 0.45 : 0.7)))
                        .opacity(level > 0.15 ? 1 : 0)
                }
            }
        }
        .clipShape(.rect(cornerRadius: corner))
        .accessibilityHidden(true)
    }
}

/// Log sheet preview: a small glass that fills with the dial.
struct LiveGlass: View {
    let fraction: Double

    var body: some View {
        ZStack(alignment: .bottom) {
            GlassShape().fill(SipColor.textPrimary.opacity(0.05))
            WaveFill(level: fraction, amplitude: 2).fill(WaterFill.gradient).clipShape(GlassShape())
            GlassShape().stroke(SipColor.textPrimary.opacity(0.25), lineWidth: 2)
        }
        .aspectRatio(0.72, contentMode: .fit)
        .animation(SipMotion.rise, value: fraction)
        .accessibilityHidden(true)
    }

    private struct GlassShape: Shape {
        func path(in rect: CGRect) -> Path {
            let inset = rect.width * 0.12
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
            p.closeSubpath()
            return p
        }
    }
}

/// Tick ruler with a Sip Blue needle and 10 ml detents. Drag to change; adjustable for VoiceOver.
struct VolumeDial: View {
    @Binding var volume: Int
    var range: ClosedRange<Int> = 50...1500
    /// Points per 10 ml step.
    private let spacing: CGFloat = 8
    @State private var dragStart: Int?

    var body: some View {
        GeometryReader { proxy in
            let mid = proxy.size.width / 2
            Canvas { context, size in
                let first = (volume - Int(mid / spacing) * 10) / 10 * 10
                var v = first
                while CGFloat(v - volume) / 10 * spacing + mid < size.width {
                    let x = CGFloat(v - volume) / 10 * spacing + mid
                    let major = v % 100 == 0
                    let h: CGFloat = major ? 26 : (v % 50 == 0 ? 18 : 10)
                    if range.contains(v) {
                        context.fill(Path(CGRect(x: x - 0.75, y: size.height - h, width: 1.5, height: h)),
                                     with: .color(SipColor.textPrimary.opacity(major ? 0.55 : 0.25)))
                    }
                    v += 10
                }
                context.fill(Path(roundedRect: CGRect(x: mid - 1.5, y: 0, width: 3, height: size.height), cornerRadius: 1.5),
                             with: .color(SipColor.action))
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 2).onChanged { g in
                let start = dragStart ?? volume
                dragStart = start
                let steps = Int((-g.translation.width / spacing).rounded())
                volume = min(max(start + steps * 10, range.lowerBound), range.upperBound)
            }.onEnded { _ in dragStart = nil })
        }
        .frame(height: 44)
        .sensoryFeedback(.selection, trigger: volume)
        .accessibilityElement()
        .accessibilityLabel("Amount")
        .accessibilityValue("\(volume) millilitres")
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 10 : -10
            volume = min(max(volume + step, range.lowerBound), range.upperBound)
        }
    }
}

/// Sheet layout: title, content, primary and secondary action. The system draws the grabber and corner.
struct SheetScaffold<Content: View>: View {
    let title: String
    var primaryTitle: String?
    var primary: (() -> Void)?
    var secondaryTitle: String?
    var secondary: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.l) {
            Text(title).sipText(.sheetTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
            content
            if let primaryTitle, let primary { Button(primaryTitle, action: primary).buttonStyle(.sipPrimary) }
            if let secondaryTitle, let secondary { Button(secondaryTitle, action: secondary).buttonStyle(.sipSecondary) }
        }
        .padding(SipSpace.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The second button on a scene page: white text on dark glass (S0405, S0406).
struct GlassCapsuleButtonStyle: ButtonStyle {
    /// Under dark glass on a bright scene, so white text keeps 4.5:1 (U-08, measured by the audit).
    static let tint = Color(hex: 0x0B2A6B).opacity(0.8)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .sipText(.button)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: SipSize.primaryButtonHeight)
            .padding(.horizontal, SipSpace.l)
            .background(Self.tint, in: .rect(cornerRadius: SipRadius.primaryButton))
            .sipGlass(.dark, in: .rect(cornerRadius: SipRadius.primaryButton))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(SipMotion.tap, value: configuration.isPressed)
            .contentShape(.rect)
    }
}

extension ButtonStyle where Self == GlassCapsuleButtonStyle {
    static var sipGlassDark: GlassCapsuleButtonStyle { GlassCapsuleButtonStyle() }
}

/// Scene-tier story pages (S0405 to S0407): the reef underwater behind white text, with a veil at the top and
/// bottom so the text stays legible (U-08). Uses its own world with up to three of the person's found species.
struct StoryBackdrop: View {
    @Environment(AppModel.self) private var model
    var camera: SceneCamera = .dive(0.7)
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some View {
        ZStack {
            SceneView(camera: camera, lighting: .day, corals: 4)
            LinearGradient(stops: [.init(color: Color(hex: 0x0B2A6B).opacity(0.6), location: 0),
                                   .init(color: Color(hex: 0x0B2A6B).opacity(0.4), location: 0.55),
                                   .init(color: Color(hex: 0x0B2A6B).opacity(0.55), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .environment(world)
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear { world.sync(fishCount: min(3, model.reef.foundIDs.count), foundIDs: model.reef.foundIDs) }
    }
}

/// A caption and a value on dark glass (S0406, S0407).
struct GlassStat: View {
    let title: String
    let value: String
    var recipe: SipGlass = .dark

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).sipText(.caption)
            Text(value).sipText(.statValue).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(recipe == .dark ? Color.white : SipColor.ink)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(recipe == .dark ? GlassCapsuleButtonStyle.tint : .clear, in: .rect(cornerRadius: 18))
        .sipGlass(recipe, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

/// M-16: a chart draws in from left to right once; Reduce Motion shows it whole.
struct DrawIn: ViewModifier {
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                // Taller than the chart so annotations above the plot ("Now", "Goal") are not cut.
                GeometryReader { g in Rectangle().frame(width: shown ? g.size.width : 0, height: g.size.height + 80).offset(y: -40) }
            }
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true } else { withAnimation(.easeInOut(duration: 0.8)) { shown = true } }
            }
    }
}

extension View {
    func drawIn() -> some View { modifier(DrawIn()) }
}
