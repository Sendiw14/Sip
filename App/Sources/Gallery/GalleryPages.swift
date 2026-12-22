import WidgetKit
import SipCore
import SwiftUI

/// Design-system pages of the Gallery (11.2): `-SipGallery scene|lightings|components|colour|type|glass|pinning|budget`.
/// Scene pages read `-SipLighting`, `-SipCamera surface|garden|dive` and `-SipProgress 0...1`.
struct GalleryPage: View {
    let name: String
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world

    private var defaults: UserDefaults { .standard }
    private var lighting: SceneLighting { world.fixedLighting ?? .day }
    private var camera: SceneCamera {
        switch defaults.string(forKey: "SipCamera") {
        case "garden": .garden
        case "dive": .dive(0.5)
        default: .surface
        }
    }
    private var progress: Double { defaults.object(forKey: "SipProgress") == nil ? 0.58 : defaults.double(forKey: "SipProgress") }

    var body: some View {
        Group {
            switch name {
            case "scene": scene(camera: camera, lighting: lighting, progress: progress)
            case "lightings": lightings
            case "themes": themes
            case "components": ScrollView { ComponentsPage().padding(SipSpace.margin) }.background(SipColor.plainBackground)
            case "colour": ScrollView { ColourPage().padding(SipSpace.margin) }.background(SipColor.plainBackground)
            case "type": ScrollView { TypePage().padding(SipSpace.margin) }.background(SipColor.plainBackground)
            case "glass": glass
            case "pinning": pinning
            case "surfaces": ScrollView { SurfacesPage().padding(SipSpace.margin) }.background(Color(hex: 0xE9EEF5))
            case "budget": BudgetPage()
            case "budgetReef": BudgetPage(camera: .garden)
            default: Text("No Gallery page \(name)")
            }
        }
        .onAppear { world.sync(fishCount: max(model.fishToday, 12), foundIDs: model.reef.foundIDs.union(["blueTang", "clownFish", "goldenKoi", "moonJelly"])) }
        .accessibilityIdentifier("gallery.\(name)")
    }

    private func scene(camera: SceneCamera, lighting: SceneLighting, progress: Double) -> some View {
        SceneView(camera: camera, progress: progress, lighting: lighting, goalML: camera == .surface ? 2_500 : nil).ignoresSafeArea()
    }

    /// The five lightings, each at the surface and in the garden.
    private var lightings: some View {
        let all: [(String, SceneLighting)] = [("Day", .day), ("Hot", .hot), ("Twilight", .twilight), ("Night", .night), ("Reef night", .night)]
        return Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(all, id: \.0) { title, l in
                GridRow {
                    SceneView(camera: .surface, progress: 0.58, lighting: l).overlay(alignment: .topLeading) { label(title) }
                    SceneView(camera: .garden, lighting: l).overlay(alignment: .topLeading) { label("\(title), garden") }
                }
            }
        }
        .padding(4)
        .background(.black)
    }

    /// The two derived reef themes (ND-06) beside the coral reef, for approval.
    private var themes: some View {
        HStack(spacing: 4) {
            ForEach([("Coral reef", SceneLighting.day), ("Kelp forest", .kelpForest), ("Lagoon", .lagoon)], id: \.0) { title, l in
                SceneView(camera: .garden, lighting: l).overlay(alignment: .topLeading) { label(title) }
            }
        }
        .padding(4)
        .background(.black)
    }

    private var glass: some View {
        ZStack {
            scene(camera: .surface, lighting: lighting, progress: 0.58)
            VStack(spacing: SipSpace.l) {
                GlassChip(text: "Lagoon · Level 4", symbol: "fish.fill", recipe: .light)
                GlassChip(text: "Lagoon · Level 4", symbol: "fish.fill", recipe: .dark)
                GlassCard(symbol: "bell.fill", title: "Next sip at 6:10 PM", subtitle: "About 500 ml keeps you on pace")
                GlassCard(symbol: "moon.stars.fill", title: "Quiet hours from 10 PM", subtitle: "Nudges pause until 7 AM", recipe: .dark)
                HStack(spacing: SipSpace.s) {
                    QuickAddButton(amount: "+250", label: "Glass") {}
                    QuickAddButton(amount: "+500", label: "Bottle") {}
                    QuickAddButton(amount: "Other", label: "Tea, coffee…", dark: true) {}
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
        }
    }

    /// The pinning rule at 85, 92 and 100 percent (6.3, ND-01).
    private var pinning: some View {
        let layout = SceneLayout.reference
        return HStack(spacing: 4) {
            ForEach([0.85, 0.92, 1.0], id: \.self) { p in
                let hero = layout.hero(progress: p)
                GeometryReader { proxy in
                    let k = proxy.size.height / 874
                    ZStack(alignment: .topLeading) {
                        SceneView(camera: .surface, progress: p, lighting: .day)
                        VStack(alignment: .leading, spacing: 0) {
                            HeroLabel(percent: Int(p * 100), remaining: "\(Int((1 - p) * 2_500)) ml", onWater: hero.onWater)
                            HeroNumber(value: Int(p * 2_500), unit: "ml", onWater: hero.onWater, shadowOpacity: hero.shadowOpacity)
                        }
                        .scaleEffect(k, anchor: .topLeading)
                        .offset(x: 20 * k, y: hero.labelTop * k)
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.caption2.bold()).foregroundStyle(.white).padding(4).background(.black.opacity(0.5), in: .rect(cornerRadius: 4)).padding(4)
    }
}

/// Runs the scene for 30 s and prints the draw times (section 10). `-SipGallery budget`.
private struct BudgetPage: View {
    /// `budgetReef` measures the Reef's garden camera (TU3.02).
    var camera: SceneCamera = .surface
    @Environment(ReefWorld.self) private var world
    @State private var report = "Measuring for 30 s"

    var body: some View {
        ZStack(alignment: .top) {
            SceneView(camera: camera, progress: 0.58, lighting: .day).ignoresSafeArea()
            Text(report).font(.caption.monospacedDigit()).padding(8).background(.white, in: .rect(cornerRadius: 8))
                .padding(.top, 60).accessibilityIdentifier("gallery.budget.report")
        }
        .task {
            world.stats = .init()
            try? await Task.sleep(for: .seconds(30))
            let s = world.stats
            report = String(format: "frames %d, static redraws %d, draw p50 %.2f ms, p95 %.2f ms, max %.2f ms",
                            s.framesDrawn, s.staticRedraws, s.percentile(0.5), s.percentile(0.95), s.percentile(1))
        }
    }
}

private struct ComponentsPage: View {
    @State private var volume = 250
    @State private var chip = 1

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.l) {
            Button("Primary") {}.buttonStyle(.sipPrimary)
            Button("Secondary") {}.buttonStyle(.sipSecondary)
            Button("Delete everything") {}.buttonStyle(.sipDestructive)
            HStack {
                ForEach(0..<3) { i in SipChip(title: ["250 ml", "330 ml", "500 ml"][i], selected: chip == i) { chip = i } }
            }
            HStack {
                ForEach(0..<3) { i in SipPreset(title: ["Glass", "Mug", "Bottle"][i], selected: chip == i) { chip = i } }
            }
            ListCard {
                SipRow(symbol: "bell.fill", tint: SipColor.action, title: "Reminders", subtitle: "Every 2 hours")
                Divider()
                SipRow(symbol: "drop.fill", tint: SipColor.teal, title: "Daily goal", subtitle: "2,500 ml")
            }
            SipCard { Text("Stat card").sipText(.statValue) }
            PaceChip(text: "Ahead by 20 ml")
            PaceChip(text: "Hot day, goal up 400 ml", tone: .warm)
            GoalLine(label: "Goal · 2,500 ml")
            HStack(spacing: SipSpace.m) {
                WaterColumn(level: 0.7).frame(width: 28, height: 120)
                WaterColumn(level: 0.4).frame(width: 28, height: 120)
                MiniWater(level: 0.6, fish: ["clown-fish", "blue-tang"]).frame(width: 140, height: 120)
                LiveGlass(fraction: Double(volume) / 1_000).frame(width: 70)
            }
            VolumeDial(volume: $volume)
            Text("\(volume) ml").sipText(.dialNumber)
            HStack { ForEach([SipColor.action, SipColor.violet, SipColor.coral, SipColor.warmth, SipColor.teal, SipColor.brown, SipColor.success], id: \.self) { IconTile(symbol: "drop.fill", accent: $0) } }
            EmptyStateView(symbol: "drop", title: "Nothing yet", message: "Your first glass shows here.")
        }
    }
}

private struct ColourPage: View {
    var body: some View {
        let swatches: [(String, Color)] = [
            ("ink", SipColor.ink), ("sipBlue", SipColor.action), ("surfaceAqua", SipColor.surfaceAqua), ("water", SipColor.accentWater),
            ("deep", SipColor.deep), ("abyss", SipColor.abyss), ("sand", SipColor.sand), ("coral", SipColor.coral), ("sun", SipColor.warmth),
            ("mint", SipColor.success), ("mintText", SipColor.mintText), ("danger", SipColor.danger), ("violet", SipColor.violet),
            ("teal", SipColor.teal), ("brown", SipColor.brown), ("selectedTint", SipColor.selectedTint), ("cardSoft", SipColor.cardSoft),
            ("plainBackground", SipColor.plainBackground), ("card", SipColor.card), ("textSecondary", SipColor.textSecondary),
        ]
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: SipSpace.m) {
            ForEach(swatches, id: \.0) { name, color in
                VStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 12).fill(color).frame(height: 56).overlay(RoundedRectangle(cornerRadius: 12).stroke(SipColor.divider))
                    Text(name).sipText(.caption).foregroundStyle(SipColor.textPrimary)
                }
            }
        }
    }
}

private struct TypePage: View {
    var body: some View {
        let styles: [(String, SipTextStyle)] = [
            ("heroNumber", .heroNumber), ("floodNumber", .floodNumber), ("dialNumber", .dialNumber), ("statHero", .statHero),
            ("largeTitle", .largeTitle), ("pageTitle", .pageTitle), ("sectionTitle", .sectionTitle), ("statValue", .statValue),
            ("sheetTitle", .sheetTitle), ("quickAdd", .quickAdd), ("button", .button), ("rowTitle", .rowTitle), ("rowTitleSmall", .rowTitleSmall),
            ("chip", .chip), ("tag", .tag), ("goalLabel", .goalLabel), ("body", .body), ("footnote", .footnote), ("caption", .caption),
            ("micro", .micro), ("legal", .legal),
        ]
        VStack(alignment: .leading, spacing: SipSpace.s) {
            ForEach(styles, id: \.0) { name, style in
                Text(style.size > 40 ? "1,450" : "\(name) \(Int(style.size))").sipText(style).foregroundStyle(SipColor.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
        }
    }
}

/// TU6.01 and TU6.02 evidence: every surface outside the app at its 8.3 size, from the same views the
/// widget extension draws. Tinted shows the single-tone water of the tinted and clear Home Screen styles.
struct SurfacesPage: View {
    /// `-SipSurfacePercent <0 to 100>` draws the widgets at another level.
    private let s: LedgerSnapshot = {
        var s = LedgerSnapshot.placeholder
        if UserDefaults.standard.object(forKey: "SipSurfacePercent") != nil {
            s.countedML = s.goalML * UserDefaults.standard.integer(forKey: "SipSurfacePercent") / 100
        }
        return s
    }()
    private let state = SipActivityAttributes.ContentState(countedML: 1_450, goalML: 2_500, nextSip: "6:10 PM", runDrunkML: 0,
                                                           runTargetML: 0, minutesToRun: nil, phase: .day, unit: .ml)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                tile(170, 170) { SmallWaterSurface(s: s, style: SurfaceStyle(accented: false)) }
                tile(170, 170) { SmallReefSurface(fish: 6, style: SurfaceStyle(accented: false)) }
            }
            tile(364, 170) { MediumSurface(s: s, style: SurfaceStyle(accented: false)) }
            HStack(spacing: 12) {
                tile(170, 170) { SmallWaterSurface(s: s, style: SurfaceStyle(accented: true)).background(Color(hex: 0x2A3346)).environment(\.colorScheme, .dark) }
                tile(170, 170) { SmallReefSurface(fish: 6, missed: true, style: SurfaceStyle(accented: false)) }
            }
            HStack(spacing: 16) {
                LockCircularSurface(s: s).frame(width: 72, height: 72)
                LockRectangularSurface(s: s).frame(width: 170, height: 72)
            }
            .padding(14).background(Color(hex: 0x1B2133), in: .rect(cornerRadius: 26)).environment(\.colorScheme, .dark)
            tile(364, 124) { LiveActivitySurface(state: state) }
            IslandExpandedSurface(state: state).padding(18).frame(width: 364)
                .background(.black, in: .rect(cornerRadius: 40))
            tile(364, 170) { StandBySurface(s: s, style: SurfaceStyle(accented: false)) }
        }
    }

    private func tile(_ w: CGFloat, _ h: CGFloat, @ViewBuilder _ content: () -> some View) -> some View {
        content().frame(width: w, height: h).clipShape(.rect(cornerRadius: 22))
    }
}
