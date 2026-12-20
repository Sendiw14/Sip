#if DEBUG
import OSLog
import QuartzCore
import SwiftUI
import UIKit

// Throwaway spikes for Upgrade 02 step U0 (SP-U1, SP-U3, SP-U4). Debug builds only.
// Opened with `-SipSpike scene|pour|glass`. Delete this file in U1 once the findings are recorded.

struct U0SpikeView: View {
    let kind: String

    var body: some View {
        switch kind {
        case "scene": SceneBudgetSpike()
        case "pour": PourScrollSpike()
        default: GlassLegibilitySpike()
        }
    }

    static var outputPath: String? { UserDefaults.standard.string(forKey: "SipSpikeOut") }
}

// MARK: - SP-U1 scene budget

/// Wave, five blurred shafts, a cached static layer and 24 animated layered fish.
/// Times every Canvas draw for 30 s and writes the numbers to `-SipSpikeOut`.
private struct SceneBudgetSpike: View {
    @State private var staticLayer: Image?
    /// Layer bitmaps rasterized once at the size they are drawn (ArtStore's job in U1).
    @State private var art: [String: Image] = [:]
    @State private var shafts: Image?
    private var cached: Bool { UserDefaults.standard.bool(forKey: "SipSpikeCached") }
    @State private var stats = DrawStats()
    private let signposter = OSSignposter(subsystem: "com.example.sip", category: "scene")

    var body: some View {
        GeometryReader { proxy in
            // Read the caches here so SwiftUI re-renders when they arrive; the Canvas closure runs outside body.
            let caches = Caches(staticLayer: staticLayer, art: art, shafts: shafts)
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let state = signposter.beginInterval("draw")
                    let start = CACurrentMediaTime()
                    draw(&context, size: size, time: timeline.date.timeIntervalSinceReferenceDate, caches: caches)
                    stats.record(draw: CACurrentMediaTime() - start, at: timeline.date)
                    signposter.endInterval("draw", state)
                }
            }
            .ignoresSafeArea()
            .task(id: proxy.size) {
                guard proxy.size.width > 0 else { return }
                staticLayer = Self.renderStatic(size: proxy.size)
                if cached {
                    art = Self.rasterizeArt()
                    shafts = Self.renderShafts(size: proxy.size, waterline: proxy.size.height * 393 / 874)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityIdentifier("spike.scene")
    }

    private struct Caches {
        let staticLayer: Image?
        let art: [String: Image]
        let shafts: Image?
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, time: Double, caches: Caches) {
        let staticLayer = caches.staticLayer, art = caches.art, shafts = caches.shafts
        if let staticLayer { context.draw(staticLayer, in: CGRect(origin: .zero, size: size)) }
        let waterline = size.height * 393 / 874

        // Water: back wave, body gradient, crest, sheen.
        let back = wave(size: size, y: waterline - 6, amplitude: 5, length: 220, phase: time * 0.6)
        context.fill(back, with: .color(Color(hex: 0x58CBF8).opacity(0.55)))
        let front = wave(size: size, y: waterline, amplitude: 4, length: 160, phase: -time * 0.9)
        context.fill(front, with: .linearGradient(
            Gradient(colors: [Color(hex: 0x58CBF8), Color(hex: 0x2496F0), Color(hex: 0x1259C3), Color(hex: 0x0A2F7A)]),
            startPoint: CGPoint(x: 0, y: waterline), endPoint: CGPoint(x: 0, y: size.height)))
        context.stroke(crest(size: size, y: waterline, amplitude: 4, length: 160, phase: -time * 0.9),
                       with: .color(.white.opacity(0.7)), lineWidth: 2)

        // Five soft shafts, blurred (cached: one blurred image, swayed as a whole).
        if let shafts {
            context.draw(shafts, in: CGRect(origin: CGPoint(x: sin(time * 0.3) * 8, y: 0), size: size))
        } else { context.drawLayer { layer in
            layer.addFilter(.blur(radius: 12))
            for i in 0..<5 {
                let x = size.width * (0.12 + Double(i) * 0.19) + sin(time * 0.3 + Double(i)) * 8
                var shaft = Path()
                shaft.move(to: CGPoint(x: x, y: waterline))
                shaft.addLine(to: CGPoint(x: x + 26, y: waterline))
                shaft.addLine(to: CGPoint(x: x + 70, y: size.height))
                shaft.addLine(to: CGPoint(x: x + 10, y: size.height))
                shaft.closeSubpath()
                layer.fill(shaft, with: .linearGradient(Gradient(colors: [.white.opacity(0.28), .white.opacity(0)]),
                                                        startPoint: CGPoint(x: 0, y: waterline), endPoint: CGPoint(x: 0, y: size.height)))
            }
        } }

        // 24 fish, layers animated about their pivots.
        let resolved = Dictionary(uniqueKeysWithValues: FishArt.all.flatMap { fish in
            fish.layers.map { name in
                let key = "\(fish.name).\(name)"
                return (key, context.resolve(art[key] ?? Image(key)))
            }
        })
        for i in 0..<24 {
            let art = FishArt.all[i % FishArt.all.count]
            let seed = Double(i) * 1.37
            let band = waterline + 40 + (size.height - waterline - 160) * (Double(i % 8) / 8)
            let speed = 0.08 + 0.04 * sin(seed)
            let u = (time * speed + seed).truncatingRemainder(dividingBy: 2)
            let goingRight = u < 1
            let x = goingRight ? -80 + (size.width + 160) * u : size.width + 80 - (size.width + 160) * (u - 1)
            let y = band + sin(time * 0.7 + seed) * 12
            drawFish(art, resolved: resolved, in: &context, at: CGPoint(x: x, y: y), width: art.width * 0.8,
                     facingRight: goingRight, beat: time * (2.0 + Double(i % 4) * 0.4) * 2 * .pi)
        }

        // A few bubbles.
        for i in 0..<12 {
            let r = 2 + Double(i % 3)
            let x = size.width * Double(i) / 12 + sin(time * 2 + Double(i)) * 4
            let y = size.height - (time * 30 + Double(i) * 70).truncatingRemainder(dividingBy: size.height - waterline)
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.5)))
        }
    }

    private func drawFish(_ art: FishArt, resolved: [String: GraphicsContext.ResolvedImage], in context: inout GraphicsContext,
                          at p: CGPoint, width: Double, facingRight: Bool, beat: Double) {
        var c = context
        let scale = width / art.viewBox.width
        c.translateBy(x: p.x, y: p.y)
        c.scaleBy(x: facingRight ? scale : -scale, y: scale)
        c.translateBy(x: -art.viewBox.width / 2, y: -art.viewBox.height / 2)
        c.rotate(by: .degrees(-2 * sin(beat)))  // body counter-rotation
        let box = CGRect(origin: .zero, size: art.viewBox)
        for layer in art.layers {
            guard let image = resolved["\(art.name).\(layer)"] else { continue }
            var l = c
            if let pivot = art.pivots[layer] {
                let angle = layer == "tail" ? 14 * sin(beat) : 16 * sin(beat / 2)
                l.translateBy(x: pivot.x, y: pivot.y)
                l.rotate(by: .degrees(angle))
                l.translateBy(x: -pivot.x, y: -pivot.y)
            }
            l.draw(image, in: box)
        }
    }

    private func wave(size: CGSize, y: Double, amplitude: Double, length: Double, phase: Double) -> Path {
        var path = crest(size: size, y: y, amplitude: amplitude, length: length, phase: phase)
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }

    private func crest(size: CGSize, y: Double, amplitude: Double, length: Double, phase: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y + sin(phase) * amplitude))
        for x in stride(from: 0.0, through: size.width, by: 6) {
            path.addLine(to: CGPoint(x: x, y: y + sin(x / length * 2 * .pi + phase) * amplitude))
        }
        return path
    }

    /// Each layer as a bitmap at the drawn width (0.8 of its reef width) and screen scale.
    @MainActor
    static func rasterizeArt() -> [String: Image] {
        var out: [String: Image] = [:]
        for fish in FishArt.all {
            let width = fish.width * 0.8
            let size = CGSize(width: width, height: width * fish.viewBox.height / fish.viewBox.width)
            for layer in fish.layers {
                let renderer = ImageRenderer(content: Image("\(fish.name).\(layer)").resizable().frame(width: size.width, height: size.height))
                renderer.scale = UIScreen.main.scale
                if let image = renderer.uiImage { out["\(fish.name).\(layer)"] = Image(uiImage: image) }
            }
        }
        return out
    }

    @MainActor
    static func renderShafts(size: CGSize, waterline: Double) -> Image? {
        let view = Canvas { layer, size in
            layer.addFilter(.blur(radius: 12))
            for i in 0..<5 {
                let x = size.width * (0.12 + Double(i) * 0.19)
                var shaft = Path()
                shaft.move(to: CGPoint(x: x, y: waterline))
                shaft.addLine(to: CGPoint(x: x + 26, y: waterline))
                shaft.addLine(to: CGPoint(x: x + 70, y: size.height))
                shaft.addLine(to: CGPoint(x: x + 10, y: size.height))
                shaft.closeSubpath()
                layer.fill(shaft, with: .linearGradient(Gradient(colors: [.white.opacity(0.28), .white.opacity(0)]),
                                                        startPoint: CGPoint(x: 0, y: waterline), endPoint: CGPoint(x: 0, y: size.height)))
            }
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    /// Sky, far ridge and reef band: drawn once per size, then reused every frame.
    @MainActor
    static func renderStatic(size: CGSize) -> Image? {
        let view = ZStack(alignment: .bottom) {
            LinearGradient(stops: [.init(color: Color(hex: 0xBDE3FF), location: 0), .init(color: Color(hex: 0xFFF3E2), location: 0.45)],
                           startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom, spacing: -20) {
                ForEach(["rock", "staghorn-pink", "brain", "kelp", "sea-fan", "tube-sponge", "staghorn-gold"], id: \.self) { name in
                    Image(name).resizable().scaledToFit().frame(maxHeight: name == "kelp" ? 220 : 110)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

private struct FishArt {
    let name: String
    let viewBox: CGSize
    let layers: [String]
    let pivots: [String: CGPoint]
    let width: Double

    static let fishLayers = ["fin-top", "fin-bottom", "tail", "body", "fin-side", "eye", "mouth"]
    static let all = [
        FishArt(name: "blue-tang", viewBox: CGSize(width: 220, height: 130), layers: fishLayers,
                pivots: ["tail": CGPoint(x: 40, y: 65), "fin-side": CGPoint(x: 151, y: 73)], width: 136),
        FishArt(name: "clown-fish", viewBox: CGSize(width: 200, height: 130), layers: fishLayers,
                pivots: ["tail": CGPoint(x: 42, y: 66), "fin-side": CGPoint(x: 138, y: 76)], width: 68),
        FishArt(name: "golden-koi", viewBox: CGSize(width: 260, height: 120),
                layers: ["tail", "fin-top", "fin-bottom", "body", "fin-side", "eye", "mouth"],
                pivots: ["tail": CGPoint(x: 72, y: 61), "fin-side": CGPoint(x: 198, y: 74)], width: 130),
    ]
}

/// Collects draw times without triggering SwiftUI updates; writes a summary once after 30 s.
private final class DrawStats {
    private var draws: [Double] = []
    private var intervals: [Double] = []
    private var first: Date?
    private var last: Date?
    private var written = false

    func record(draw: Double, at date: Date) {
        guard !written else { return }
        if first == nil { first = date }
        if let last { intervals.append(date.timeIntervalSince(last)) }
        last = date
        draws.append(draw)
        if date.timeIntervalSince(first!) >= 30 { write() }
    }

    private func write() {
        written = true
        let sorted = draws.sorted()
        func ms(_ v: Double) -> String { String(format: "%.2f ms", v * 1000) }
        let p = { (q: Double) in sorted[min(sorted.count - 1, Int(Double(sorted.count) * q))] }
        let mean = draws.reduce(0, +) / Double(draws.count)
        let meanInterval = intervals.reduce(0, +) / Double(max(intervals.count, 1))
        let long = intervals.filter { $0 > 1.5 / 60 }.count
        let text = """
        frames \(draws.count) over 30 s
        draw mean \(ms(mean)), p50 \(ms(p(0.5))), p95 \(ms(p(0.95))), max \(ms(sorted.last ?? 0))
        frame interval mean \(ms(meanInterval)) (\(String(format: "%.1f", 1 / meanInterval)) fps), intervals over 25 ms: \(long)

        """
        if let path = U0SpikeView.outputPath { try? text.write(toFile: path, atomically: true, encoding: .utf8) }
    }
}

// MARK: - SP-U3 pour and scroll

/// A scroll view whose upper part is "water". Holding still for 0.25 s arms pouring and locks
/// scrolling; moving first scrolls. State is exposed for UI tests as `spike.state` and `spike.offset`.
private struct PourScrollSpike: View {
    private enum Phase: Equatable { case idle, pouring(Date), logged(Int), cancelled }
    @State private var phase = Phase.idle
    @State private var offset: CGFloat = 0
    @State private var fingerY: CGFloat = 0
    private let waterTop: CGFloat = 200

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    Color(hex: 0xBDE3FF).frame(height: waterTop)
                    Color(hex: 0x2496F0).frame(height: 500).padding(.top, waterTop)
                }
                .frame(height: waterTop + 500)
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityIdentifier("spike.water")
                .accessibilityLabel("Water")
                .modifier(PourGestureChoice(swiftUI: pour, uiKit: pourPress))
                ForEach(0..<30) { i in
                    Text("Row \(i)").frame(maxWidth: .infinity, minHeight: 54).background(.white)
                }
            }
        }
        .scrollDisabled(isPouring)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { _, new in offset = new }
        .overlay(alignment: .top) {
            TimelineView(.periodic(from: .now, by: 0.1)) { context in
                VStack {
                    Text(label(at: context.date)).accessibilityIdentifier("spike.state")
                    Text("offset \(Int(offset.rounded()))").accessibilityIdentifier("spike.offset")
                }
                .font(.footnote.monospaced()).padding(8).background(.white, in: .capsule).padding(.top, 60)
            }
        }
        .ignoresSafeArea()
    }

    private var isPouring: Bool { if case .pouring = phase { true } else { false } }

    /// Default route: a UIKit long press. It fails as soon as the finger moves more than 10 pt, so the
    /// scroll pan wins; once it has begun the scroll pan cannot start, and it keeps reporting the finger.
    private var pourPress: PourPress {
        PourPress { location in
            if !isPouring { phase = .pouring(.now) }
            fingerY = location.y
        } ended: { cancelled in
            guard case .pouring(let start) = phase else { return }
            let amount = Self.amount(after: Date.now.timeIntervalSince(start))
            phase = cancelled || fingerY < waterTop ? .cancelled : (amount >= 30 ? .logged(amount) : .cancelled)
        }
    }

    /// First try, kept for the record (`-SipSpikeGesture swiftui`): in UI tests a drag did not scroll with it attached.
    private var pour: some Gesture {
        LongPressGesture(minimumDuration: 0.25, maximumDistance: 10)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
            .onChanged { value in
                switch value {
                case .second(true, let drag):
                    if !isPouring { phase = .pouring(.now) }
                    if let drag { fingerY = drag.location.y }
                default: break
                }
            }
            .onEnded { value in
                guard case .pouring(let start) = phase else { return }
                let amount = Self.amount(after: Date.now.timeIntervalSince(start))
                // Releasing above the waterline cancels.
                phase = fingerY < waterTop - offset && fingerY > 0 ? .cancelled : (amount >= 30 ? .logged(amount) : .cancelled)
            }
    }

    private func label(at date: Date) -> String {
        switch phase {
        case .idle: "idle"
        case .pouring(let start): "pouring \(Self.amount(after: date.timeIntervalSince(start)))"
        case .logged(let ml): "logged \(ml)"
        case .cancelled: "cancelled"
        }
    }

    /// 50 ml a second for the first 0.5 s, then 120 ml a second, in 10 ml steps, stopping at 1,000 ml.
    static func amount(after seconds: Double) -> Int {
        let ml = seconds <= 0.5 ? 50 * seconds : 25 + 120 * (seconds - 0.5)
        return min(1000, Int(ml / 10) * 10)
    }
}

private struct PourGestureChoice<G: Gesture>: ViewModifier {
    let swiftUI: G
    let uiKit: PourPress
    func body(content: Content) -> some View {
        if UserDefaults.standard.string(forKey: "SipSpikeGesture") == "swiftui" {
            content.simultaneousGesture(swiftUI)
        } else {
            content.gesture(uiKit)
        }
    }
}

private struct PourPress: UIGestureRecognizerRepresentable {
    let changed: (CGPoint) -> Void
    let ended: (_ cancelled: Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0.25
        press.allowableMovement = 10
        return press
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: changed(context.converter.localLocation)
        case .ended: ended(false)
        case .cancelled, .failed: ended(true)
        default: break
        }
    }
}

// MARK: - SP-U4 glass legibility

/// A grid of glass capsules with text over a pack render. Recipe and tint come from
/// `-SipSpikeRecipe light|dark` and `-SipSpikeTint <0...1>`; the background from `-SipSpikeBG <path>`.
private struct GlassLegibilitySpike: View {
    private let defaults = UserDefaults.standard
    private var dark: Bool { defaults.string(forKey: "SipSpikeRecipe") == "dark" }
    private var tint: Double { defaults.object(forKey: "SipSpikeTint") == nil ? 0.74 : defaults.double(forKey: "SipSpikeTint") }

    var body: some View {
        ZStack {
            if let path = defaults.string(forKey: "SipSpikeBG"), let image = UIImage(contentsOfFile: path) {
                Image(uiImage: image).resizable().ignoresSafeArea()
            }
            GlassEffectContainer {
                ZStack {  // the container stacks its children; a ZStack keeps .position in screen points
                ForEach(0..<9) { row in
                    ForEach(0..<2) { column in
                        Text("Hold the water to pour")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(dark ? Color.white : Color(hex: 0x0B1220))
                            .lineLimit(1)
                            .fixedSize()
                            .frame(width: 200, height: 36)
                            .glassEffect(.regular.tint((dark ? Color(hex: 0x0A2F7A) : .white).opacity(tint)), in: .capsule)
                            .position(x: 105 + Double(column) * 192, y: 60 + Double(row) * 90)
                    }
                }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .ignoresSafeArea()
        }
        .statusBarHidden()
    }
}
#endif
