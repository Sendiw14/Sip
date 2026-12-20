import SipCore
import SwiftUI

/// 08, 08b and 80: the procedural reef (WOW-13). The engine decides, this view draws.
struct ReefView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let reef = model.reef
        let fish = model.fishToday
        NavigationStack {
            ZStack {
                ReefScene(fishCount: fish, corals: reef.corals, foundIDs: reef.foundIDs,
                          night: model.phase == .night || model.phase == .goalDone,
                          theme: model.profile.reefTheme)
                    .ignoresSafeArea()
                FitOrScroll {
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("Level \(reef.level) · \(reef.levelName)")
                        .font(SipFont.caption).foregroundStyle(SipColor.textPrimary)
                        .padding(.horizontal, SipSpace.m).padding(.vertical, SipSpace.s)
                        .glassEffect(.regular, in: .capsule)
                    Text("Your reef").font(SipFont.largeTitle).foregroundStyle(.white)
                    Text("\(fish) fish today · \(reef.corals) coral\(reef.corals == 1 ? "" : "s")")
                        .font(SipFont.headline).foregroundStyle(.white.opacity(0.95))
                    Group {
                        if model.entries.isEmpty { firstDayCard } else { rulesCard(reef) }
                    }
                    .padding(.top, SipSpace.s)
                    Spacer()
                }
                .padding(.horizontal, SipSpace.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: Route.themes) { Label("Themes", systemImage: "paintpalette.fill") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: Route.reefdex) { Label("Reefdex", systemImage: "square.grid.3x3.fill") }
                }
            }
            .sipRoutes()
        }
        .accessibilityIdentifier(model.entries.isEmpty ? "screen.80" : "screen.08")
    }

    private var firstDayCard: some View {
        VStack(alignment: .leading, spacing: SipSpace.m) {
            Text("An empty lagoon, for now.").font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
            Text("Your first fish hatches at \(SipConfig.firstFishPercent.value)% of today's goal.")
                .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            Button("Log my first glass") { model.moment = .log }.buttonStyle(.sipPrimary)
        }
        .padding(SipSpace.l)
        .glassEffect(.regular, in: .rect(cornerRadius: SipRadius.card))
    }

    private func rulesCard(_ reef: ReefState) -> some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("Each glass adds a fish. Each goal day grows coral.")
                .font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
            if let next = reef.nextVisitor {
                let left = next.target - next.progress
                Text(nextLine(next.species, rule: next.species.rule, left: left))
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            } else if let toLevel = reef.goalDaysToNextLevel {
                Text("\(toLevel) more goal day\(toLevel == 1 ? "" : "s") to the next level.")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            }
        }
        .padding(SipSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: SipRadius.card))
    }

    private func nextLine(_ s: Species, rule: UnlockRule, left: Int) -> String {
        switch rule {
        case .goalStreak: "\(left) more goal day\(left == 1 ? "" : "s") in a row brings a \(s.name)."
        default: "\(left) more goal day\(left == 1 ? "" : "s") unlock\(left == 1 ? "s" : "") a \(s.name)."
        }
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
