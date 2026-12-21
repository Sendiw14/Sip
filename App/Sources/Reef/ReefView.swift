import SipCore
import SwiftUI

/// 08, 08b and 80 (S0501, S0502, S0504): the reef on the shared scene engine, in the garden camera.
/// The world (flock, generation) is the one Today shows; RootView keeps it in step with the model (TU3.01).
/// Motion (TU3.02): M-08 dive in, M-09 scatter, M-10 tap a fish, M-14 swim with the chrome away.
/// M-13 (look around) is cut, as the cut order allows (D-42).
struct ReefView: View {
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var depth = 0.0
    @State private var shown = false
    @State private var arrivals = 0
    @State private var scatters = 0
    @State private var tag: FishTag?
    @State private var lastTouch = Date.now
    @State private var chromeHidden = false
    @State private var pressStart: Date?
    @State private var following = false
    @AppStorage("SipReefSwimHints") private var swimHints = 0

    struct FishTag: Equatable {
        let id: Int
        let speciesID: String
        let text: String
        let point: CGPoint
    }

    /// Idle time before the chrome fades `[sample]` (M-14).
    static let idleSeconds = 4.0

    var body: some View {
        let reef = model.reef
        NavigationStack {
            GeometryReader { proxy in
                let size = proxy.size
                let k = size.height / 874
                ZStack(alignment: .topLeading) {
                    SceneView(camera: .dive(depth), lighting: lighting, corals: reef.corals)
                        .opacity(shown ? 1 : 0)
                        .contentShape(.rect)
                        .gesture(touch(size))
                        .accessibilityElement()
                        .accessibilityLabel("Reef with \(model.fishToday) fish and \(reef.corals) coral colonies")
                        .accessibilityValue("\(world.flock.creatures.count) creatures")
                        .accessibilityIdentifier("08.scene")
                    if let ghost = ghostArt(reef) {
                        GhostVisitor(art: ghost, progress: ghostProgress(reef), width: 96 * k, scale: displayScale,
                                     still: world.fixedTime != nil)
                            .opacity(shown ? 1 : 0)
                            .offset(x: 18 * size.width / 402, y: 296 * k)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    if model.entries.isEmpty || (model.fishToday == 0 && model.todayEntries.isEmpty && reef.corals <= 1) {
                        Egg(width: 46 * size.width / 402)
                            .position(x: size.width / 2, y: 531 * k)
                            .opacity(shown ? 1 : 0)
                    }
                    if let tag { tagView(tag, size: size) }
                    chrome(reef, size: size, k: k)
                        .opacity(chromeHidden ? 0 : 1)
                        .allowsHitTesting(!chromeHidden)
                        .accessibilityHidden(chromeHidden)
                    if chromeHidden, swimHints < 3 {
                        GlassChip(text: "Tap anywhere to bring controls back", symbol: "hand.tap.fill", recipe: .dark)
                            .frame(maxWidth: .infinity)
                            .offset(y: size.height - 120 * k)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                }
                .task(id: size.height) { await startStill(size) }
            }
            .ignoresSafeArea()
            .toolbar(.hidden, for: .navigationBar)
            .toolbarVisibility(chromeHidden ? .hidden : .visible, for: .tabBar)
            .sipRoutes()
        }
        .onAppear { diveIn() }
        .onDisappear { leave() }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: arrivals)
        .sensoryFeedback(.impact(weight: .light), trigger: scatters)
        .sensoryFeedback(.selection, trigger: tag?.id)
        // M-11: the success pattern when a visitor is earned and swims in.
        .sensoryFeedback(.success, trigger: model.reef.foundIDs.count)
        .task(id: tag) {
            guard tag != nil, world.fixedTime == nil else { return }
            try? await Task.sleep(for: .seconds(ReefFlock.holdSeconds))
            withAnimation(.easeOut(duration: 0.2)) { tag = nil }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                checkIdle()
            }
        }
        .accessibilityIdentifier(model.entries.isEmpty ? "screen.80" : "screen.08")
    }

    // MARK: Motion

    /// M-08: the camera goes from the surface to the garden in 0.6 s, with a soft tick on arrival.
    /// Reduce Motion and Low Power Mode cross-fade instead; stills start in the garden.
    private func diveIn() {
        lastTouch = .now
        if world.fixedTime != nil || reduceMotion || ReefWorld.frameInterval != nil {
            depth = 1
            withAnimation(world.fixedTime != nil ? nil : .easeInOut(duration: 0.3)) { shown = true }
            return
        }
        shown = true
        withAnimation(.easeInOut(duration: 0.6)) { depth = 1 } completion: { arrivals += 1 }
    }

    private func leave() {
        depth = 0
        shown = false
        tag = nil
        chromeHidden = false
        world.attract(nil)
    }

    /// M-14: after a while without a touch the chrome and tab bar fade, unless motion is reduced, VoiceOver
    /// is on, the reef is empty or a tag is open.
    private func checkIdle() {
        let canSwim = !reduceMotion && !voiceOver && !model.entries.isEmpty && world.fixedTime == nil
            && model.selectedTab == .reef && tag == nil && pressStart == nil
        guard canSwim, !chromeHidden, Date.now.timeIntervalSince(lastTouch) > Self.idleSeconds else { return }
        withAnimation(.easeInOut(duration: 0.4)) { chromeHidden = true }
    }

    /// One gesture for the scene: a tap opens a fish's tag or scatters the school (M-09, M-10); a press that
    /// moves or holds becomes a finger the fish follow (M-14). When the chrome is away, the first tap only
    /// brings it back.
    private func touch(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                lastTouch = .now
                if pressStart == nil { pressStart = .now }
                let moved = hypot(value.translation.width, value.translation.height)
                if !following, !reduceMotion, !chromeHidden,
                   moved > 10 || Date.now.timeIntervalSince(pressStart ?? .now) > 0.35 {
                    following = true
                    tag = nil
                }
                if following {
                    world.attract(.init(x: value.location.x / max(size.width, 1), depth: value.location.y / max(size.height, 1)))
                }
            }
            .onEnded { value in
                defer {
                    pressStart = nil
                    following = false
                    world.attract(nil)
                    lastTouch = .now
                }
                if chromeHidden {
                    withAnimation(.easeInOut(duration: 0.3)) { chromeHidden = false }
                    swimHints += 1
                    return
                }
                if !following { tap(at: value.location, size: size) }
            }
    }

    private func tap(at p: CGPoint, size: CGSize) {
        if let (c, point) = creature(near: p, size: size) {
            world.hold(c.id)
            withAnimation(.spring(duration: 0.3)) { tag = FishTag(id: c.id, speciesID: c.speciesID, text: tagText(for: c), point: point) }
        } else {
            withAnimation(.easeOut(duration: 0.2)) { tag = nil }
            guard !reduceMotion else { return }
            if world.scatter(atX: p.x / max(size.width, 1), depth: p.y / max(size.height, 1)) > 0 { scatters += 1 }
        }
    }

    /// The nearest creature within reach of a finger, in the garden camera (y is depth times height).
    private func creature(near p: CGPoint, size: CGSize) -> (ReefFlock.Creature, CGPoint)? {
        let hits = world.flock.creatures.map { c in (c, CGPoint(x: c.x * size.width, y: c.depth * size.height)) }
        guard let best = hits.min(by: { hypot($0.1.x - p.x, $0.1.y - p.y) < hypot($1.1.x - p.x, $1.1.y - p.y) }),
              hypot(best.1.x - p.x, best.1.y - p.y) < 48 else { return nil }
        return best
    }

    /// "Blue Tang · joined 7:05 AM": the counted glass that brought the fish (fish i is the i-th counted glass).
    private func tagText(for c: ReefFlock.Creature) -> String {
        let name = ReefCatalog.species.first { $0.id == c.speciesID }?.name ?? "A fish"
        if asleep { return "\(name) · sleeping" }
        if c.kind == .jelly { return "\(name) · drifting" }
        let glasses = model.todayEntries.filter { $0.countedML >= SipConfig.fishMinCountedML.value }.sorted { $0.loggedAt < $1.loggedAt }
        guard glasses.indices.contains(c.id) else { return name }
        return "\(name) · joined \(glasses[c.id].loggedAt.formatted(date: .omitted, time: .shortened))"
    }

    private func tagView(_ tag: FishTag, size: CGSize) -> some View {
        // The tag grows into the species screen (TU3.04 adds the zoom).
        NavigationLink(value: Route.species(tag.speciesID)) {
            HStack(spacing: 6) {
                Circle().fill(SipColor.link).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(tag.text).sipText(.tag).foregroundStyle(SipColor.ink)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .sipGlass(.light, in: .capsule)
            .environment(\.colorScheme, .light)
            .fixedSize()
        }
        .buttonStyle(.plain)
        .position(x: min(max(tag.point.x, 110), size.width - 110), y: max(tag.point.y - 44, 120))
        .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
        .accessibilityIdentifier("08.fishTag")
    }

    /// Gallery stills: S0503 with the chrome away, and a tapped Blue Tang with its tag.
    private func startStill(_ size: CGSize) async {
        guard let still = Gallery.reefStill, size.height > 0 else { return }
        switch still {
        case .swim:
            chromeHidden = true
        case .tag:
            let fish = world.flock.creatures.first { $0.speciesID == "blueTang" } ?? world.flock.creatures.first
            guard let fish else { return }
            let point = CGPoint(x: fish.x * size.width, y: fish.depth * size.height)
            tag = FishTag(id: fish.id, speciesID: fish.speciesID, text: tagText(for: fish), point: point)
        }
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

    /// How far the next visitor is along its rule, 0 to 1 (M-11).
    private func ghostProgress(_ reef: ReefState) -> Double {
        guard let next = reef.nextVisitor, next.target > 0 else { return 0 }
        return min(1, max(0, Double(next.progress) / Double(next.target)))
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

/// M-11: the next visitor glides on a slow path at 26 percent opacity with a 1.5 pt blur, sharper with each
/// goal day toward arrival. Reduce Motion holds it still.
private struct GhostVisitor: View {
    let art: SpeciesArt
    let progress: Double
    let width: CGFloat
    let scale: CGFloat
    /// Gallery stills hold the glide so evidence repeats.
    var still = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || still)) { timeline in
            let t = reduceMotion || still ? 0 : timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(ArtStore.shared.layers(of: art, width: width, scale: scale), id: \.0) { $0.1 }
            }
            // Faint until the last goal days, as S0501 draws it two days away `[derived]`.
            .blur(radius: 1.5 * (1 - progress * progress))
            .opacity(0.26 + 0.34 * progress * progress)
            .offset(x: 24 * sin(t / 11), y: 8 * sin(t / 7))
        }
    }
}

/// S0504: the egg that hatches the first fish at a quarter of the goal. Drawn as a shape: the pack has no egg
/// art and it is not a species (D-44). It wobbles on a tap; under Reduce Motion it only ticks.
private struct Egg: View {
    let width: CGFloat
    @State private var wobbles = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shell: some View {
        let colors: [Color] = [Color(hex: 0xFFE2A8), Color(hex: 0xF7A944), Color(hex: 0xE07B1F)]
        let fill = RadialGradient(colors: colors, center: UnitPoint(x: 0.38, y: 0.32), startRadius: 1, endRadius: width * 0.8)
        return Ellipse()
            .fill(fill)
            .frame(width: width, height: width * 1.3)
            .shadow(color: Color(hex: 0xFFC46B).opacity(0.7), radius: width * 0.5)
    }

    var body: some View {
        let a: Double = reduceMotion ? 0 : 1
        return shell
            .keyframeAnimator(initialValue: 0.0, trigger: wobbles) { egg, angle in
                egg.rotationEffect(.degrees(angle), anchor: .bottom)
            } keyframes: { _ in
                KeyframeTrack(\.self) {
                    SpringKeyframe(-9 * a, duration: 0.12)
                    SpringKeyframe(7 * a, duration: 0.14)
                    SpringKeyframe(-4 * a, duration: 0.14)
                    SpringKeyframe(0, duration: 0.2)
                }
            }
            .frame(width: 64, height: max(64, width * 1.3))
            .contentShape(.rect)
            .onTapGesture { wobbles += 1 }
            .sensoryFeedback(.impact(weight: .light), trigger: wobbles)
            .accessibilityElement()
            .accessibilityLabel("Egg. Your first fish hatches at \(SipConfig.firstFishPercent.value) percent of today's goal.")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { wobbles += 1 }
            .accessibilityIdentifier("80.egg")
    }
}
