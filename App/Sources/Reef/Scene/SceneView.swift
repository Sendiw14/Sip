import SipCore
import SwiftUI

/// Where the scene looks (6.1): the surface for Today, the garden for Reef, or a point of the dive between.
enum SceneCamera: Equatable, Hashable {
    case surface, garden
    case dive(Double)

    /// 0 at the surface, 1 in the garden.
    var depth: Double {
        switch self {
        case .surface: 0
        case .garden: 1
        case .dive(let t): t.isFinite ? min(max(t, 0), 1) : 0
        }
    }
}

extension Color {
    init(_ c: RGBA) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a) }
}

/// Draws every water and reef view (upgrade prompt 6). Static layers are cached as images per size,
/// lighting and camera; water, shafts, kelp, creatures and particles are drawn each frame.
/// Boxes come from the 402 by 874 Figma frame (`design/sip2/layers/S0202-today.txt`, `S0501-reef.txt`), scaled.
struct SceneView: View, @preconcurrency Animatable {
    var camera: SceneCamera
    /// Today's progress toward the goal, 0 to 1. Animated: a log springs the level with the hero (M-01).
    var progress: Double = 0
    /// The goal flood (7.3): 0 leaves the water at its level, 1 has it over the top of the screen.
    var flood: Double = 0
    var lighting: SceneLighting
    /// Colonies shown, in the order they grow (at most eight).
    var corals = 8
    /// Draws the 500 ml scale at the right edge when set.
    var goalML: Int?
    /// Boxes of the chrome's text and controls; particles stay 8 pt clear of them (6.7).
    var keepClear: [CGRect] = []
    /// At night, the Moon Jelly glows through the night wash (S0801, S0802). Off by default.
    var glowingJelly = false

    @Environment(ReefWorld.self) private var world
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var cache = SceneCache()

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(progress, camera.depth), flood) }
        set {
            progress = newValue.first.first
            if newValue.first.second != camera.depth { camera = .dive(newValue.first.second) }
            flood = newValue.second
        }
    }

    /// The layout every screen shares with its chrome: the header starts 62 of 874 down and is 62 pt of text, which does
    /// not scale with the screen; the tab bar is 84 from the bottom.
    static func layout(_ size: CGSize) -> SceneLayout {
        SceneLayout(dateLineBottom: 62 * size.height / 874 + 62, tabBarTop: size.height - 84)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let key = SceneCache.Key(size: size, camera: (camera.depth * 20).rounded() / 20, lighting: lighting, corals: corals, keepClear: keepClear)
            // Read here so the Canvas redraws when the cache fills (state read only inside Canvas is not tracked).
            // While a new camera step renders, the last layers stay up, so a dive never blinks.
            let layers = cache.layers
            let generation = world.generation
            let fixed = world.fixedTime
            TimelineView(.animation(minimumInterval: ReefWorld.frameInterval, paused: reduceMotion || !world.isRunning)) { timeline in
                Canvas { ctx, size in
                    world.frame(at: timeline.date, reduceMotion: reduceMotion)
                    let t = reduceMotion ? 0 : (fixed ?? world.flock.time)
                    _ = generation
                    let start = ContinuousClock.now
                    draw(&ctx, size: size, t: t, layers: layers)
                    let took = ContinuousClock.now - start
                    world.stats.record(Double(took.components.attoseconds) / 1e15 + Double(took.components.seconds) * 1000)
                }
            }
            .task(id: key) {
                guard size.width > 0, size.height > 0 else { return }
                cache = SceneCache(key: key, layers: render(key))
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Geometry

    private func layout(_ size: CGSize) -> SceneLayout { Self.layout(size) }

    /// The water's top for this camera: the waterline at the surface, above the screen in the garden or a flood.
    private func waterTop(_ size: CGSize) -> CGFloat {
        let surface = layout(size).waterline(progress: progress)
        let top = surface + (-40 - surface) * camera.depth
        return CGFloat(top + (-40 - top) * min(max(flood, 0), 1))
    }

    /// Maps a garden box (reference frame) to this camera: Today sees the seabed smaller, at the bottom `[derived]`.
    private func place(_ r: CGRect, _ size: CGSize, depth: Double) -> CGRect {
        let sx = size.width / 402, sy = size.height / 874
        let garden = CGRect(x: r.minX * sx, y: r.minY * sy, width: r.width * sx, height: r.height * sy)
        let k = 0.8
        let bottom = 867 * sy + (r.maxY - 722) * k * sy
        let today = CGRect(x: garden.midX - garden.width * k / 2, y: bottom - garden.height * k, width: garden.width * k, height: garden.height * k)
        let d = CGFloat(depth)
        return CGRect(x: today.minX + (garden.minX - today.minX) * d, y: today.minY + (garden.minY - today.minY) * d,
                      width: today.width + (garden.width - today.width) * d, height: today.height + (garden.height - today.height) * d)
    }

    private struct Placed {
        let name: String
        let box: CGRect
        let surfaceOpacity: Double
    }

    private static let rocks = [Placed(name: "rock", box: CGRect(x: -70, y: 590, width: 253, height: 138), surfaceOpacity: 0.6),
                                Placed(name: "rock", box: CGRect(x: 250, y: 600, width: 220, height: 120), surfaceOpacity: 0.6)]
    private static let kelp = [CGRect(x: -14, y: 420, width: 94, height: 315), CGRect(x: 330, y: 400, width: 104, height: 345)]
    /// Growth order: the first colony is the first goal day.
    private static let colonies = [
        Placed(name: "staghorn-pink", box: CGRect(x: 24, y: 566, width: 120, height: 156), surfaceOpacity: 0.85),
        Placed(name: "sea-fan", box: CGRect(x: 262, y: 560, width: 143, height: 162), surfaceOpacity: 0.8),
        Placed(name: "brain", box: CGRect(x: 78, y: 664, width: 117, height: 75), surfaceOpacity: 0.85),
        Placed(name: "staghorn-gold", box: CGRect(x: 318, y: 610, width: 96, height: 125), surfaceOpacity: 0.85),
        Placed(name: "table", box: CGRect(x: 190, y: 650, width: 122, height: 79), surfaceOpacity: 0.85),
        Placed(name: "tube-sponge", box: CGRect(x: 322, y: 660, width: 79, height: 94), surfaceOpacity: 0.85),
        Placed(name: "anemone", box: CGRect(x: 0, y: 676, width: 101, height: 72), surfaceOpacity: 0.85),
        Placed(name: "starfish", box: CGRect(x: 168, y: 742, width: 31, height: 31), surfaceOpacity: 0.85),
    ]

    /// The colony that grows on goal day `n` (1-based), for the flood.
    static func colonyName(day n: Int) -> String { colonies[max(0, n - 1) % colonies.count].name }

    // MARK: Static layers

    private func render(_ key: SceneCache.Key) -> SceneCache.Layers {
        world.stats.staticRedraws += 1
        let size = key.size, depth = key.camera
        func image(_ draw: @escaping (inout GraphicsContext, CGSize) -> Void) -> Image? {
            let renderer = ImageRenderer(content: Canvas(renderer: draw).frame(width: size.width, height: size.height))
            renderer.scale = displayScale
            return renderer.uiImage.map { Image(uiImage: $0) }
        }
        let backdrop = image { ctx, size in drawBackdrop(&ctx, size, depth: depth, lighting: key.lighting) }
        let seabed = image { ctx, size in drawSeabed(&ctx, size, depth: depth, lighting: key.lighting) }
        let coral = image { ctx, size in
            for c in Self.colonies.prefix(key.corals) {
                ctx.opacity = c.surfaceOpacity + (1 - c.surfaceOpacity) * depth
                draw(c.name, in: place(c.box, size, depth: depth), &ctx)
            }
        }
        let shafts = image { ctx, size in drawShafts(&ctx, size) }
        return .init(backdrop: backdrop, seabed: seabed, coral: coral, shafts: shafts)
    }

    private func draw(_ name: String, in rect: CGRect, _ ctx: inout GraphicsContext) {
        if let image = ArtStore.shared.image(name, width: rect.width, scale: displayScale) {
            ctx.draw(image, in: rect)
        }
    }

    /// Sky, glow, cloud, stars and moon at the surface; the under-water gradient and surface light in the garden.
    private func drawBackdrop(_ ctx: inout GraphicsContext, _ size: CGSize, depth: Double, lighting l: SceneLighting) {
        let sx = size.width / 402, sy = size.height / 874
        let full = Path(CGRect(origin: .zero, size: size))
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x * sx, y: y * sy, width: w * sx, height: h * sy) }

        // Garden: the reef gradient fills the screen.
        ctx.fill(full, with: .linearGradient(Gradient(stops: zip(l.reef, SceneLighting.reefStops).map { .init(color: Color($0), location: $1) }),
                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        let surface = Path(ellipseIn: box(-180, -230, 520, 420))
        ctx.fill(surface, with: .radialGradient(Gradient(colors: [.white.opacity(0.55 * (1 - l.nightWash)), .white.opacity(0)]),
                                                center: CGPoint(x: 80 * sx, y: -20 * sy), startRadius: 0, endRadius: 260 * sx))
        guard depth < 1 else { return }

        var sky = ctx
        sky.opacity = 1 - depth
        sky.fill(full, with: .linearGradient(Gradient(stops: zip(l.sky, SceneLighting.skyStops).map { .init(color: Color($0), location: $1) }),
                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        let glow = l.heat > 0.5 ? box(110, -140, 480, 480) : l.moonOpacity > 0.5 ? box(172, -10, 300, 300) : box(170, -70, 380, 380)
        sky.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [Color(l.glow), Color(l.glow.opacity(0))]),
                                                               center: CGPoint(x: glow.midX, y: glow.midY), startRadius: 0, endRadius: glow.width / 2))
        if l.starOpacity > 0 {
            var rng = SplitMix(seed: 7)
            for _ in 0..<44 {
                let p = CGPoint(x: rng.next() * size.width, y: (44 + rng.next() * 330) * sy)
                let r = rng.range(0.8, 1.8)
                guard clear(CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) else { continue }
                sky.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.85 * l.starOpacity)))
            }
        }
        if l.moonOpacity > 0 {
            sky.fill(Path(ellipseIn: box(300, 100, 46, 46)), with: .color(Color(hex: 0xF4F1E2).opacity(l.moonOpacity)))
        }
        // One soft cloud, paper-cut: overlapping flat lobes.
        var cloud = sky
        cloud.opacity = (1 - depth) * 0.75 * l.cloudOpacity
        let c = box(235, 215, 138, 33)
        var lobes = Path()
        lobes.addRoundedRect(in: CGRect(x: c.minX, y: c.maxY - c.height * 0.55, width: c.width, height: c.height * 0.55), cornerSize: CGSize(width: c.height * 0.27, height: c.height * 0.27))
        lobes.addEllipse(in: CGRect(x: c.minX + c.width * 0.18, y: c.minY + c.height * 0.15, width: c.width * 0.32, height: c.height * 0.75))
        lobes.addEllipse(in: CGRect(x: c.minX + c.width * 0.42, y: c.minY, width: c.width * 0.36, height: c.height * 0.9))
        cloud.fill(lobes, with: .color(.white))
    }

    /// Far reef ridges, rocks, sand and caustics.
    private func drawSeabed(_ ctx: inout GraphicsContext, _ size: CGSize, depth: Double, lighting l: SceneLighting) {
        let sx = size.width / 402, sy = size.height / 874
        func ridge(top: CGFloat, color: Color, phase: Double) {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: size.height))
            p.addLine(to: CGPoint(x: 0, y: top))
            let steps = 16
            for i in 1...steps {
                let x = size.width * CGFloat(i) / CGFloat(steps)
                p.addLine(to: CGPoint(x: x, y: top + CGFloat(sin(Double(i) * 0.9 + phase) * 14 + cos(Double(i) * 0.37) * 8) * sy))
            }
            p.addLine(to: CGPoint(x: size.width, y: size.height))
            p.closeSubpath()
            ctx.fill(p, with: .color(color))
        }
        // Today shows one ridge at 706; the garden shows two (459 and 556) `[Figma2]`.
        let d = CGFloat(depth)
        if depth > 0 { ridge(top: (459 + (706 - 459) * (1 - d)) * sy, color: Color(hex: 0x2B7DE0).opacity(0.45 * depth), phase: 0.4) }
        ridge(top: (556 + (706 - 556) * (1 - d)) * sy, color: Color(hex: 0x164DB0).opacity(0.7 + 0.1 * depth), phase: 2.1)

        for r in Self.rocks {
            var c = ctx
            c.opacity = r.surfaceOpacity + (0.95 - r.surfaceOpacity) * depth
            draw(r.name, in: place(r.box, size, depth: depth), &c)
        }
        guard depth > 0 else { return }
        var sand = ctx
        sand.opacity = depth
        let back = place(CGRect(x: 0, y: 663, width: 402, height: 211), size, depth: depth)
        let front = place(CGRect(x: 0, y: 685, width: 402, height: 189), size, depth: depth)
        sand.fill(Path(CGRect(x: 0, y: back.minY, width: size.width, height: size.height - back.minY)), with: .color(Color(hex: 0x6F93D6)))
        sand.fill(Path(CGRect(x: 0, y: front.minY, width: size.width, height: size.height - front.minY)),
                  with: .linearGradient(Gradient(colors: [Color(hex: 0xF6E7C3), Color(hex: 0xC6AE84)]),
                                        startPoint: CGPoint(x: 0, y: front.minY), endPoint: CGPoint(x: 0, y: size.height)))
        for (x, y, w, h) in [(135.0, 739.0, 10.0, 6.0), (230, 773, 12, 7), (278, 750, 8, 5), (35, 769, 10, 6)] {
            sand.fill(Path(ellipseIn: place(CGRect(x: x, y: y, width: w, height: h), size, depth: depth)), with: .color(Color(hex: 0xB79E74).opacity(0.6)))
        }
        var caustics = sand
        caustics.opacity = depth * 0.28 * (1 - l.nightWash)
        for y0 in [733.0, 778, 824] {
            var p = Path()
            for i in 0...24 {
                let x = size.width * CGFloat(i) / 24
                let y = place(CGRect(x: 0, y: y0 + sin(Double(i) * 1.3) * 9, width: 1, height: 1), size, depth: depth).minY
                if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
            }
            caustics.stroke(p, with: .color(.white), lineWidth: 1.8 * sx)
        }
    }

    /// Five soft shafts `[Figma2]`, drawn once and then placed under the surface each frame.
    private func drawShafts(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let sx = size.width / 402
        ctx.addFilter(.blur(radius: 8))
        for (x, w) in [(30.0, 220.0), (110, 230), (200, 190), (250, 270), (-40, 160)] {
            var p = Path()
            p.move(to: CGPoint(x: (x + w * 0.35) * sx, y: 0))
            p.addLine(to: CGPoint(x: (x + w * 0.55) * sx, y: 0))
            p.addLine(to: CGPoint(x: (x + w) * sx, y: size.height))
            p.addLine(to: CGPoint(x: x * sx, y: size.height))
            p.closeSubpath()
            ctx.fill(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.30), .white.opacity(0)]),
                                              startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        }
    }

    // MARK: Per frame

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double, layers: SceneCache.Layers?) {
        let depth = camera.depth
        let top = waterTop(size)
        if let backdrop = layers?.backdrop { ctx.draw(backdrop, in: CGRect(origin: .zero, size: size)) }
        if depth < 1 { drawWater(&ctx, size, top: top, t: t, depth: depth) }
        if let shafts = layers?.shafts {
            var s = ctx
            s.opacity = lighting.shaftStrength * (0.26 + 0.04 * depth) / 0.30
            let start = max(top + 10, 0)
            s.clip(to: Path(CGRect(x: 0, y: start, width: size.width, height: size.height - start)))
            s.draw(shafts, in: CGRect(x: 0, y: start, width: size.width, height: size.height * (0.46 + 0.34 * depth)))
        }
        if lighting.nightWash > 0, depth < 0.5 {
            // S0207 draws the night water near navy (about #14265F at mid depth); the token's 40 percent wash alone left
            // it teal. This extra wash sits under the creatures, so the fish keep the token's dimming only. It fades out on the way down; the garden is unchanged.
            let y = max(top, 0)
            ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: size.height - y)),
                     with: .color(Color(hex: 0x040A2B).opacity(lighting.nightWash * 1.25 * (1 - depth * 2))))
        }
        if let seabed = layers?.seabed { ctx.draw(seabed, in: CGRect(origin: .zero, size: size)) }
        drawKelp(&ctx, size, t: t, depth: depth)
        if let coral = layers?.coral { ctx.draw(coral, in: CGRect(origin: .zero, size: size)) }
        drawCreatures(&ctx, size, top: top, t: t, depth: depth)
        drawBubbles(&ctx, size, top: top, t: t, depth: depth)
        if depth < 1 {
            // Depth shade over the bottom 220 pt at the surface.
            var shade = ctx
            shade.opacity = 1 - depth
            let y = size.height - 220
            shade.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 220)),
                       with: .linearGradient(Gradient(colors: [Color(hex: 0x082668).opacity(0), Color(hex: 0x082668).opacity(0.6)]),
                                             startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: size.height)))
        }
        if lighting.nightWash > 0 {
            let wash = depth > 0.5 ? Color(hex: 0x030824).opacity(0.5 * lighting.nightWash / 0.4) : Color(hex: 0x040A2B).opacity(lighting.nightWash)
            ctx.fill(Path(CGRect(x: 0, y: max(top, 0), width: size.width, height: size.height - max(top, 0))), with: .color(wash))
            drawPlankton(&ctx, size, top: top, t: t, depth: depth)
            if glowingJelly { drawJellyGlow(&ctx, size, top: top, t: t, depth: depth) }
        }
        if let goalML, depth < 0.5 { drawScale(&ctx, size, goalML: goalML, top: top) }
    }

    /// Back wave, body gradient, white crest and surface sheen `[Figma2]`.
    private func drawWater(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat, t: Double, depth: Double) {
        func wave(_ y: CGFloat, amp: CGFloat, phase: Double, length: Double) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: size.height))
            let steps = 30
            for i in 0...steps {
                let x = size.width * CGFloat(i) / CGFloat(steps)
                p.addLine(to: CGPoint(x: x, y: y + amp * CGFloat(sin(Double(x) / Double(size.width) * 2 * .pi * length + phase))))
            }
            p.addLine(to: CGPoint(x: size.width, y: size.height))
            p.closeSubpath()
            return p
        }
        var c = ctx
        c.opacity = 1 - depth
        // M-01 tilt: the surface leans with the phone, up to 4 degrees, about the middle.
        let lean = CGFloat(tan(world.tilt))
        if lean != 0 {
            c.translateBy(x: size.width / 2, y: top)
            c.concatenate(CGAffineTransform(a: 1, b: lean, c: 0, d: 1, tx: 0, ty: 0))
            c.translateBy(x: -size.width / 2, y: -top)
        }
        c.fill(wave(top - 10, amp: 5, phase: t * 0.9 + 1.4, length: 1.1), with: .color(Color(hex: 0x9FE2FF).opacity(0.7)))
        c.fill(wave(top, amp: 4, phase: t * 1.3, length: 1.4),
               with: .linearGradient(WaterFill.stops, startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: size.height)))
        var crest = c
        crest.clip(to: wave(top, amp: 4, phase: t * 1.3, length: 1.4))
        crest.fill(Path(CGRect(x: 0, y: top - 6, width: size.width, height: 12)), with: .color(.white.opacity(0.7)))
        crest.fill(Path(CGRect(x: 0, y: top + 8, width: size.width, height: 68)),
                   with: .linearGradient(Gradient(colors: [.white.opacity(0.45), .white.opacity(0)]),
                                         startPoint: CGPoint(x: 0, y: top + 8), endPoint: CGPoint(x: 0, y: top + 76)))
        // Section 10: ripple and shimmer never run while the flood draws its particles.
        guard !reduceMotion, ReefWorld.frameInterval == nil, flood == 0 else { return }
        // M-12 heat shimmer: a slow band of light runs along the surface on hot days, 3 s loop.
        if lighting.heat > 0.5 {
            let x = CGFloat((t / 3).truncatingRemainder(dividingBy: 1)) * (size.width + 240) - 120
            var h = crest
            h.fill(Path(CGRect(x: x - 120, y: top - 8, width: 240, height: 34)),
                   with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.35), .white.opacity(0)]),
                                         startPoint: CGPoint(x: x - 120, y: 0), endPoint: CGPoint(x: x + 120, y: 0)))
        }
        // M-02 ripple: rings spread on the surface from where a log came from.
        let now = Date.now
        for r in world.ripples {
            let age = now.timeIntervalSince(r.start)
            guard age >= 0, age < 0.9 else { continue }
            let k = age / 0.9
            let w = 40 + 260 * k, hgt = 10 + 30 * k
            c.stroke(Path(ellipseIn: CGRect(x: r.x * size.width - w / 2, y: top - hgt / 2 + 4, width: w, height: hgt)),
                     with: .color(.white.opacity(0.75 * (1 - k))), lineWidth: 2.5)
        }
    }

    /// Kelp sways from the base, up to 5 degrees at the tip, period 5 to 7 s, out of phase (6.6).
    private func drawKelp(_ ctx: inout GraphicsContext, _ size: CGSize, t: Double, depth: Double) {
        for (i, box) in Self.kelp.enumerated() {
            let r = place(box, size, depth: depth)
            let period = 5.0 + Double(i) * 1.7
            let angle = Angle.degrees(5 * sin(t * 2 * .pi / period + Double(i) * 2.3))
            var c = ctx
            c.opacity = 0.7 + 0.3 * depth
            c.translateBy(x: r.midX, y: r.maxY)
            c.rotate(by: angle)
            c.translateBy(x: -r.midX, y: -r.maxY)
            draw("kelp", in: r, &c)
        }
    }

    private func drawCreatures(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat, t: Double, depth: Double) {
        // With little water fish stay out of view at the surface (6.5).
        let visible = depth > 0 || progress >= 0.2
        guard visible else { return }
        for c in world.flock.creatures {
            let (x, y) = position(c, size, top: top, depth: depth)
            let far = c.kind == .fish && c.id % 5 == 4
            var cc = ctx
            cc.opacity = far ? 0.5 : 1
            if case .art(let name) = ArtRegistry.source(for: c.speciesID), let art = ArtRegistry.species[c.speciesID] {
                let surfaceWidth = art.todayWidth ?? art.reefWidth * 0.8
                let width = (surfaceWidth + (art.reefWidth - surfaceWidth) * depth) * c.scale * (far ? 0.5 : 1)
                _ = name
                drawArt(art, creature: c, at: CGPoint(x: x, y: y), width: width, t: t, &cc)
            } else if let species = ReefCatalog.species.first(where: { $0.id == c.speciesID }) {
                let length = (56 + 14 * depth) * c.scale * (far ? 0.5 : 1)
                ReefArt.drawFish(species, in: &cc, at: CGPoint(x: x, y: y), length: length, facingRight: c.facingRight, wag: c.phase)
            }
        }
    }

    private func position(_ c: ReefFlock.Creature, _ size: CGSize, top: CGFloat, depth: Double) -> (CGFloat, CGFloat) {
        let lower = size.height * 600 / 874
        let gardenY = c.depth * size.height
        let surfaceY = top + 50 + (c.depth - 0.18) / 0.62 * max(lower - top - 50, 20)
        return (c.x * size.width, surfaceY + (gardenY - surfaceY) * depth)
    }

    /// A soft lavender halo, then the jelly again over the wash, so it reads as glowing.
    private func drawJellyGlow(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat, t: Double, depth: Double) {
        for c in world.flock.creatures {
            guard let art = ArtRegistry.species[c.speciesID], art.motion == .jelly else { continue }
            let (x, y) = position(c, size, top: top, depth: depth)
            let surfaceWidth = art.todayWidth ?? art.reefWidth * 0.8
            let width = (surfaceWidth + (art.reefWidth - surfaceWidth) * depth) * c.scale
            let r = width * 1.6
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xC9BEFF).opacity(0.45 * lighting.nightWash / 0.4), .clear]),
                                           center: CGPoint(x: x, y: y), startRadius: width * 0.2, endRadius: r))
            var lit = ctx
            lit.opacity = min(1, lighting.nightWash / 0.4)
            drawArt(art, creature: c, at: CGPoint(x: x, y: y), width: width, t: t, &lit)
        }
    }

    /// Animates the layers, not the picture (6.6).
    private func drawArt(_ art: SpeciesArt, creature c: ReefFlock.Creature, at p: CGPoint, width: CGFloat, t: Double, _ ctx: inout GraphicsContext) {
        let k = width / art.size.width
        let height = art.size.height * k
        var base = ctx
        base.translateBy(x: p.x, y: p.y)
        var squash: CGFloat = 1
        var tail = 0.0, fin = 0.0, body = 0.0, trail = 0.0
        switch art.motion {
        case .fish:
            if !c.facingRight { base.scaleBy(x: -1, y: 1) }
            base.rotate(by: .radians(-c.tilt))
            tail = 14 * sin(c.phase)
            body = -2 * sin(c.phase)
            fin = 16 * sin(c.phase / 2)
        case .jelly:
            squash = 1 - 0.08 * CGFloat(sin(c.phase * .pi))
            trail = 6 * sin(t * 2 * .pi / 2.4 - 0.2 * 2 * .pi / 2.4)
        case .glide:
            break
        }
        base.rotate(by: .degrees(body))
        base.translateBy(x: -width / 2, y: -height / 2)
        for layer in art.layers {
            guard let image = ArtStore.shared.image(art.layerName(layer), width: width, scale: displayScale) else { continue }
            var l = base
            let pivot = art.pivots[layer].map { CGPoint(x: $0.x * k, y: $0.y * k) }
            let angle: Double = switch layer {
            case "tail": tail
            case "fin-side": fin
            case "tentacles": trail
            default: 0
            }
            if layer == "bell" || layer == "frill" {
                l.translateBy(x: 0, y: height * 0.3 * (1 - squash))
                l.scaleBy(x: 1, y: squash)
            }
            if let pivot, angle != 0 {
                l.translateBy(x: pivot.x, y: pivot.y)
                l.rotate(by: .degrees(angle))
                l.translateBy(x: -pivot.x, y: -pivot.y)
            }
            l.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// Bubbles rise with a slight wobble and fade near the surface; never inside the chrome (6.7).
    private func drawBubbles(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat, t: Double, depth: Double) {
        let count = depth > 0.5 ? 10 : 5
        let ceiling = max(top, 0)
        let span = size.height * 0.75 - ceiling
        guard span > 40 else { return }
        for i in 0..<count {
            var rng = SplitMix(seed: UInt64(5_000 + i))
            let d = rng.range(6, 14)
            let rise = (t * rng.range(14, 26) + rng.next() * span).truncatingRemainder(dividingBy: span)
            let y = size.height * 0.75 - rise
            let x = rng.next() * size.width + CGFloat(sin(t * 1.6 + Double(i))) * 4
            let rect = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
            guard clear(rect) else { continue }
            var c = ctx
            c.opacity = min(1, (y - ceiling) / 40) * 0.8
            draw("bubble", in: rect, &c)
        }
    }

    /// Glowing plankton at night, kept clear of the chrome.
    /// In the garden (the Reef, S0502) the bioluminescence carries the light: more specks, cyan, brighter `[Figma2]`.
    /// Today's surface camera keeps the first 18 white specks unchanged.
    private func drawPlankton(_ ctx: inout GraphicsContext, _ size: CGSize, top: CGFloat, t: Double, depth: Double) {
        let reef = depth > 0.5
        for i in 0..<(reef ? 46 : 18) {
            var rng = SplitMix(seed: UInt64(9_000 + i))
            let x = rng.next() * size.width + CGFloat(sin(t * 0.3 + Double(i))) * 6
            let floor = reef ? 110 * size.height / 874 : max(top, 0) + 30
            let y = floor + rng.next() * (size.height * 0.8 - floor + (reef ? 0 : 30))
            let r = rng.range(1.2, 2.4) * (reef ? 0.9 : 1)
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            guard clear(rect) else { continue }
            let pulse = 0.55 + 0.35 * sin(t * 1.1 + Double(i) * 1.7)
            let halo = reef ? Color(hex: 0x3FE3F2).opacity(0.3 * pulse) : Color(hex: 0xB9F3FF).opacity(0.25 * pulse)
            ctx.fill(Path(ellipseIn: rect.insetBy(dx: -r, dy: -r)), with: .color(halo))
            ctx.fill(Path(ellipseIn: rect), with: .color((reef ? Color(hex: 0x8FF4FF) : Color(hex: 0xE6FBFF)).opacity(reef ? min(1, pulse + 0.25) : pulse)))
        }
    }

    /// Ticks every 500 ml at the right edge and a "1 L" mark `[Figma2]`.
    private func drawScale(_ ctx: inout GraphicsContext, _ size: CGSize, goalML: Int, top: CGFloat) {
        guard goalML > 0 else { return }
        let l = layout(size)
        let perML = (l.emptyLineY - l.goalLineY) / Double(goalML)
        var ml = 500
        while ml < goalML {
            let y = CGFloat(l.emptyLineY - perML * Double(ml))
            let under = y > top
            ctx.fill(Path(CGRect(x: size.width - 9, y: y - 1, width: 9, height: 2)),
                     with: .color(under ? .white.opacity(0.6) : (lighting.chromeOnDark > 0.5 ? .white.opacity(0.5) : SipColor.ink.opacity(0.3))))
            if ml == 1000 {
                ctx.draw(Text("1 L").font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(under ? .white.opacity(0.75) : SipColor.ink.opacity(0.6)),
                         at: CGPoint(x: size.width - 21, y: y), anchor: .center)
            }
            ml += 500
        }
    }

    private func clear(_ rect: CGRect) -> Bool {
        !keepClear.contains { $0.insetBy(dx: -8, dy: -8).intersects(rect) }
    }
}

/// The cached static layers for one size, lighting and camera step.
struct SceneCache {
    struct Key: Equatable {
        let size: CGSize
        let camera: Double
        let lighting: SceneLighting
        let corals: Int
        let keepClear: [CGRect]
    }

    struct Layers {
        let backdrop: Image?
        let seabed: Image?
        let coral: Image?
        let shafts: Image?
    }

    var key: Key?
    var layers: Layers?
}

extension WaterFill {
    static let stops = Gradient(stops: [.init(color: Color(hex: 0x58CBF8), location: 0), .init(color: Color(hex: 0x2496F0), location: 0.30),
                                        .init(color: Color(hex: 0x1259C3), location: 0.68), .init(color: Color(hex: 0x0A2F7A), location: 1)])
}
