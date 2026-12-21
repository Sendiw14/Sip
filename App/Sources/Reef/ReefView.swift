import SipCore
import SwiftUI

/// 08, 08b and 80 (S0501, S0502, S0504): the reef on the shared scene engine, in the garden camera.
/// The world (flock, generation) is the one Today shows; RootView keeps it in step with the model (TU3.01).
struct ReefView: View {
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let reef = model.reef
        NavigationStack {
            GeometryReader { proxy in
                let size = proxy.size
                let k = size.height / 874
                ZStack(alignment: .topLeading) {
                    SceneView(camera: .garden, lighting: lighting, corals: reef.corals)
                        .accessibilityElement()
                        .accessibilityLabel("Reef with \(model.fishToday) fish and \(reef.corals) coral colonies")
                        .accessibilityValue("\(world.flock.creatures.count) creatures")
                        .accessibilityIdentifier("08.scene")
                    if let ghost = ghostArt(reef) {
                        // The next visitor waits as a faint silhouette, as S0501 draws the Sea Turtle `[Figma2]`.
                        ZStack {
                            ForEach(ArtStore.shared.layers(of: ghost, width: 96 * k, scale: displayScale), id: \.0) { $0.1 }
                        }
                        .opacity(0.26)
                        .offset(x: 18 * size.width / 402, y: 296 * k)
                        .accessibilityHidden(true)
                    }
                    chrome(reef, size: size, k: k)
                }
            }
            .ignoresSafeArea()
            .toolbar(.hidden, for: .navigationBar)
            .sipRoutes()
        }
        .accessibilityIdentifier(model.entries.isEmpty ? "screen.80" : "screen.08")
    }

    /// The clock decides day or night, as on Today; the theme recolours the water by day (S0507).
    private var lighting: SceneLighting {
        if let fixed = world.fixedLighting { return fixed }
        let clock = LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: false)
        if asleep { return .night }
        return switch model.profile.reefTheme {
        case .coral: clock
        case .kelp: .kelpForest
        case .lagoon: .lagoon
        case .night: .night
        }
    }

    /// Night keeps the old rule: after quiet hours or a late finished day the reef sleeps (08b).
    private var asleep: Bool {
        if let fixed = world.fixedLighting { return fixed.chromeOnDark > 0.5 }
        return model.phase == .night || model.phase == .goalDone
            || LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: false).nightWash > 0.3
    }

    private func chrome(_ reef: ReefState, size: CGSize, k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: SipSpace.m) {
            HStack(alignment: .center) {
                GlassChip(text: chipText(reef), symbol: "water.waves", recipe: .dark)
                    .accessibilityIdentifier("08.levelChip")
                Spacer(minLength: SipSpace.s)
                HStack(spacing: 0) {
                    NavigationLink(value: Route.themes) {
                        Image(systemName: "paintpalette.fill").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Reef themes")
                    NavigationLink(value: Route.reefdex) {
                        Image(systemName: "square.grid.3x3.fill").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Reefdex")
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .sipGlass(.dark, in: .capsule)
            }
            .padding(.top, 60 * k)
            if model.entries.isEmpty {
                firstDayCard
            } else if let line = arrivalLine(reef) {
                GlassChip(text: line, symbol: "tortoise.fill", recipe: .dark)
                    .padding(.top, max(0, 266 * k - 60 * k - 44 - SipSpace.m))
                    .accessibilityIdentifier("08.arrival")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SipSpace.floatingMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func chipText(_ reef: ReefState) -> String {
        asleep ? "Night reef · Level \(reef.level) · asleep"
               : "\(reef.levelName) · Level \(reef.level) · \(model.fishToday) fish"
    }

    /// The next visitor's art, when the pack has it (U-05: no invented species).
    private func ghostArt(_ reef: ReefState) -> SpeciesArt? {
        guard !model.entries.isEmpty, let next = reef.nextVisitor else { return nil }
        return ArtRegistry.species[next.species.id]
    }

    private func arrivalLine(_ reef: ReefState) -> String? {
        if let next = reef.nextVisitor {
            let left = next.target - next.progress
            return "\(next.species.name) · \(left) goal day\(left == 1 ? "" : "s") away"
        }
        if let toLevel = reef.goalDaysToNextLevel {
            return "Level \(reef.level + 1) · \(toLevel) goal day\(toLevel == 1 ? "" : "s") away"
        }
        return nil
    }

    /// S0504: the empty lagoon card under the chip.
    private var firstDayCard: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("An empty lagoon, for now.").sipText(.rowTitle)
            Text("Your first fish hatches at \(SipConfig.firstFishPercent.value) percent of today's goal.")
                .sipText(.footnote).foregroundStyle(SipColor.ink.opacity(0.8))
            Button("Log my first glass") { model.moment = .log }
                .buttonStyle(.sipPrimary)
                .padding(.top, SipSpace.xs)
        }
        .foregroundStyle(SipColor.ink)
        .padding(SipSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
        .environment(\.colorScheme, .light)
    }
}

/// Layers back to front: water, light shafts, kelp, coral, fish, bubbles (10.6).
struct ReefScene: View {
    let fishCount: Int
    let corals: Int
    let foundIDs: Set<String>
    let night: Bool
    var theme: ReefTheme = .coral
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    private let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        TimelineView(.animation(minimumInterval: lowPower ? 1 / 30 : nil, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in draw(&ctx, size, t) }
        }
        .accessibilityElement()
        .accessibilityLabel("Reef with \(fishCount) fish and \(corals) coral colonies")
    }

    private var dark: Bool { night || scheme == .dark || theme == .night }

    /// Water colours per theme (32); night darkens whichever theme is active.
    private var water: (top: UInt32, bottom: UInt32) {
        switch theme {
        case .coral: dark ? (0x0A2A55, 0x020814) : (0x2E8FEA, 0x0B3F9E)
        case .kelp: dark ? (0x0B2E24, 0x020A08) : (0x2FA37A, 0x0D4A3A)
        case .lagoon: dark ? (0x0A3A44, 0x02090C) : (0x3FD0D8, 0x1180A0)
        case .night: (0x0A1640, 0x01030C)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height
        let top = Color(hex: water.top), bottom = Color(hex: water.bottom)
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))

        if dark {
            var rng = SeededRandom(seed: 7)
            for _ in 0..<30 {
                let p = CGPoint(x: rng.next() * w, y: rng.next() * h * 0.35)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: 2, height: 2)), with: .color(.white.opacity(0.5)))
            }
        } else {
            for i in 0..<4 {
                let x = w * (0.15 + Double(i) * 0.25) + sin(t * 0.3 + Double(i)) * 20
                var shaft = Path()
                shaft.move(to: CGPoint(x: x - 20, y: 0))
                shaft.addLine(to: CGPoint(x: x + 20, y: 0))
                shaft.addLine(to: CGPoint(x: x + 90, y: h * 0.8))
                shaft.addLine(to: CGPoint(x: x - 10, y: h * 0.8))
                ctx.fill(shaft, with: .color(.white.opacity(0.06)))
            }
        }

        // Sand
        var sand = Path()
        sand.move(to: CGPoint(x: 0, y: h * 0.86))
        sand.addCurve(to: CGPoint(x: w, y: h * 0.84), control1: CGPoint(x: w * 0.3, y: h * 0.80), control2: CGPoint(x: w * 0.7, y: h * 0.90))
        sand.addLine(to: CGPoint(x: w, y: h))
        sand.addLine(to: CGPoint(x: 0, y: h))
        ctx.fill(sand, with: .color(dark ? Color(hex: 0x2A2A35) : Color(hex: 0xE9D6A8)))

        // Kelp
        for i in 0..<3 {
            let baseX = w * [0.08, 0.9, 0.62][i]
            var kelp = Path()
            kelp.move(to: CGPoint(x: baseX, y: h * 0.88))
            for s in 1...8 {
                let y = h * 0.88 - CGFloat(s) * h * 0.05
                kelp.addLine(to: CGPoint(x: baseX + sin(t * 0.8 + Double(s) * 0.6 + Double(i)) * 10, y: y))
            }
            ctx.stroke(kelp, with: .color(Color(hex: 0x2E8B57).opacity(dark ? 0.5 : 0.85)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        }

        // Coral colonies
        let coralColors: [UInt32] = [0xFF7A8C, 0xFFA940, 0xB07CFF, 0xFF5A6E, 0xFFC83D]
        let colonies = min(corals, 8)
        for i in 0..<colonies {
            var rng = SeededRandom(seed: UInt64(100 + i))
            let x = w * (0.1 + 0.8 * (Double(i) + rng.range(0.2, 0.8)) / Double(max(colonies, 1)))
            ReefArt.drawCoral(seed: UInt64(200 + i), in: &ctx, base: CGPoint(x: x, y: h * 0.87),
                              height: h * rng.range(0.16, 0.24), sway: t * 0.6, colorHex: coralColors[i % coralColors.count])
        }

        // Fish swim in depth bands; each takes a found species.
        let pool = ReefCatalog.species.filter { foundIDs.contains($0.id) }
        let species = pool.isEmpty ? [ReefCatalog.species[0]] : pool
        for i in 0..<min(fishCount, SipConfig.fishDrawCap.value) {
            var rng = SeededRandom(seed: UInt64(1_000 + i))
            let s = species[i % species.count]
            let length = CGFloat(rng.range(34, 52))
            let speed = rng.range(18, 34) * (rng.next() > 0.5 ? 1 : -1) * (night ? 0.4 : 1)
            let span = w + length * 3
            var x = (rng.range(0, span) + t * speed).truncatingRemainder(dividingBy: span)
            if x < 0 { x += span }
            let band = h * rng.range(0.32, 0.74)
            let y = band + sin(t * 0.9 + Double(i)) * 14
            ReefArt.drawFish(s, in: &ctx, at: CGPoint(x: x - length * 1.5, y: y), length: length,
                             facingRight: speed > 0, wag: t * 7 + Double(i))
        }

        // Bubbles
        for i in 0..<10 {
            var rng = SeededRandom(seed: UInt64(5_000 + i))
            let x = rng.next() * w
            let rise = (t * rng.range(20, 40) + rng.next() * h).truncatingRemainder(dividingBy: h)
            let r = rng.range(2, 5)
            ctx.stroke(Path(ellipseIn: CGRect(x: x + sin(t + Double(i)) * 6, y: h - rise, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.5)), lineWidth: 1)
        }
    }
}

/// 31 Reefdex: found species show art, unfound show a silhouette.
struct ReefdexView: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Species?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: SipSpace.m), count: 3)

    var body: some View {
        let reef = model.reef
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.xl) {
                Text("\(reef.foundIDs.count) of \(ReefCatalog.species.count) found. Rare fish visit on streak days.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                LazyVGrid(columns: columns, spacing: SipSpace.m) {
                    ForEach(ReefCatalog.species) { s in
                        let found = reef.foundIDs.contains(s.id)
                        Button { selected = s } label: {
                            VStack(spacing: SipSpace.xs) {
                                SpeciesPortrait(species: s, found: found).frame(height: 64)
                                Text(found ? s.name : "?").font(SipFont.caption).foregroundStyle(SipColor.textPrimary)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .padding(SipSpace.s)
                            .frame(maxWidth: .infinity)
                            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(found ? s.name : "Not found yet")
                    }
                }
                if let next = reef.nextVisitor {
                    SipCard {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("Next likely visitor").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            Text(next.species.name).font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                            Text(next.species.rule.description).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                            ProgressView(value: Double(next.progress), total: Double(next.target)) {
                                EmptyView()
                            } currentValueLabel: {
                                Text("\(next.progress)/\(next.target)")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
        .background(SipColor.surface)
        .navigationTitle("Reefdex")
        .sheet(item: $selected) { s in
            SpeciesDetail(species: s, found: reef.foundIDs.contains(s.id))
        }
        .accessibilityIdentifier("screen.31")
    }
}

/// G-05 species detail.
struct SpeciesDetail: View {
    let species: Species
    let found: Bool

    var body: some View {
        VStack(spacing: SipSpace.l) {
            SpeciesPortrait(species: species, found: found).frame(height: 160)
            Text(found ? species.name : "Not found yet").font(SipFont.title).foregroundStyle(SipColor.textPrimary)
            Text(found ? "Found: \(species.rule.description.lowercased())" : species.rule.description)
                .font(SipFont.body).foregroundStyle(SipColor.textSecondary).multilineTextAlignment(.center)
        }
        .padding(SipSpace.xl)
        .presentationDetents([.medium])
        .accessibilityIdentifier("screen.G-05")
    }
}
