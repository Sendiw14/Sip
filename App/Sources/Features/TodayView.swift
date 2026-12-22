import SipCore
import SwiftUI
import UIKit

/// Today on the scene (U2, S0201 to S0210): the whole screen is the glass. The water level is progress, the
/// number floats on the surface, the goal line waits near the top. Scrolling dives under the surface (M-06).
/// Screen ids 04 (day), 16 (morning) and 17 (night) are kept (U-03).
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var editing: DrinkEntry?
    @State private var path = NavigationPath()
    /// 0 at the surface, 1 once the first page has scrolled away.
    @State private var dive = 0.0
    @State private var tilt = TiltSensor()
    /// While pouring, what the water shows on top of today's total (7.2: a preview, never data).
    @State private var previewML = 0

    var body: some View {
        NavigationStack(path: $path) {
            // Full-screen coordinates, the scene's own: the chrome is placed on its layout.
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .top) {
                    SceneView(camera: .dive(reduceMotion ? 0 : dive),
                              progress: model.goalML > 0 ? Double(model.countedToday + previewML) / Double(model.goalML) : 0, lighting: lighting,
                              corals: model.reef.corals, goalML: model.goalML)
                        .ignoresSafeArea()
                    ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            TodayScenePage(size: size, lighting: lighting, diving: dive > 0.05, submerged: dive > 0.5 || !path.isEmpty, previewML: $previewML)
                            TodayDive(editing: $editing)
                                .id("dive")
                                .padding(.horizontal, SipSpace.floatingMargin)
                                // The list rests above the seabed, which stays in view under it (S0206).
                                .padding(.bottom, 184)
                        }
                        .environment(\.colorScheme, .light)
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea()
                    .task {
                        // Gallery stills of states only a gesture reaches (S0206, S0302).
                        switch Gallery.todayStill {
                        case .dive:
                            try? await Task.sleep(for: .milliseconds(300))
                            reader.scrollTo("dive", anchor: .top)
                        case .edit: editing = model.todayEntries.first { $0.kind == .water && $0.volumeML == 250 } ?? model.todayEntries.last
                        default: break
                        }
                    }
                    }
                    .onScrollGeometryChange(for: Double.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                        let next = size.height > 0 && y.isFinite ? min(max(y / (size.height * 0.6), 0), 1) : 0
                        if (next > 0.5) != (dive > 0.5) { withAnimation(SipMotion.collapse) { dive = next } } else { dive = next }
                    }
                    if dive > 0.5 {
                        CollapsedHeader(lighting: lighting)
                            .padding(.horizontal, SipSpace.floatingMargin)
                            .padding(.top, 58 * size.height / 874)
                            .transition(.opacity)
                    }
                }
            }
            .ignoresSafeArea()
            .toolbar(.hidden, for: .navigationBar)
            .sipRoutes()
            .sheet(item: $editing) { EditEntrySheet(entry: $0) }
        }
        // Under the surface, on pages pushed from Today and at accessibility sizes, where the page is a long stack, the first
        // page's toast is out of view; Undo stays in reach here.
        .overlay(alignment: .bottom) {
            if let toast = model.toast, dive > 0.5 || !path.isEmpty || typeSize.isAccessibilitySize {
                UndoToast(toast: toast)
                    .padding(.horizontal, SipSpace.margin)
                    .padding(.bottom, path.isEmpty ? 20 : 70)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : SipMotion.lighting, value: lighting)
        .onAppear { startTilt() }
        .onDisappear { tilt.stop(world) }
        .onChange(of: reduceMotion) { startTilt() }
        .onChange(of: scenePhase) { startTilt() }
        .accessibilityIdentifier(model.phase == .morning ? "screen.16" : model.phase == .day ? "screen.04" : "screen.17")
    }

    /// `-SipLighting` holds it for stills; otherwise the clock and the appearance setting decide (6.4).
    private var lighting: SceneLighting {
        world.fixedLighting ?? LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: model.isHotDay)
    }

    /// No tilt under Reduce Motion or Low Power Mode (M-01), nor in the background.
    private func startTilt() {
        if reduceMotion || ReefWorld.frameInterval != nil || scenePhase != .active { tilt.stop(world) } else { tilt.start(into: world) }
    }
}

// MARK: - The first page: chrome over the surface

/// Places Today's chrome on the scene's own layout so the hero rides the waterline (6.3) and nothing sits under
/// the tab bar. At accessibility text sizes the chrome stacks in reading order instead (9.4).
private struct TodayScenePage: View {
    let size: CGSize
    let lighting: SceneLighting
    let diving: Bool
    /// Under the surface or under a pushed page: the toast is then shown over the stack, not here.
    let submerged: Bool
    @Binding var previewML: Int
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("SipPourCount") private var pourCount = 0
    @State private var pour: PourSession?
    @State private var pourPoint: CGPoint = .zero
    @State private var pourTask: Task<Void, Never>?
    @State private var haptic = PourHaptic(kind: .arm, count: 0)
    @State private var floats: [FloatTag] = []
    @State private var lightDayExpanded = false

    /// Text colour is measured against the sky where it sits (U-08): the header near the top, the hero at its height.
    private var onDark: Bool { lighting.prefersWhiteText(atFraction: 0.12) }
    private var chromeInk: Color { onDark ? .white : SipColor.ink }
    private var heroOnDark: Bool { lighting.prefersWhiteText(atFraction: max(0, Double(hero.labelTop / max(size.height, 1)) + 0.06)) }
    private var heroInk: Color { heroOnDark ? .white : SipColor.ink }
    /// Twilight's mid sky gives neither white nor ink 4.5:1, so small text there sits on a light glass ground.
    private var headerNeedsGround: Bool { lighting.bestTextContrast(atFraction: 0.13) < 4.5 }
    private var heroNeedsGround: Bool {
        if typeSize.isAccessibilitySize { return false }
        // Over the goal the number is in the water while the label row is still up at the wave line, half sky, half crest.
        guard !hero.onWater else { return true }
        let f = max(0, Double(hero.labelTop / max(size.height, 1)) + 0.01)
        // The label's quieter grey (textSecondary) is what fails first on a mid-tone sky.
        return lighting.bestTextContrast(atFraction: f) < 4.5
            || (!heroOnDark && RGBA.contrast(RGBA(hex: 0x5B6472), lighting.sky(atFraction: f)) < 4.5)
    }
    /// The preview while pouring: nothing is written until release (7.2).
    private var shownCounted: Int { model.countedToday + (pour?.previewML ?? 0) }
    private var shownProgress: Double { model.goalML > 0 ? Double(shownCounted) / Double(model.goalML) : 0 }
    private var layout: SceneLayout { SceneView.layout(size) }
    private var hero: SceneLayout.Hero { layout.hero(progress: shownProgress) }
    /// For a few glasses before the goal the label row climbs through the goal line. The line steps aside then: once the
    /// hero is pinned it has its own place between the row and the number.
    private var heroCrossesGoal: Bool {
        !hero.pinned && hero.chipTop < layout.goalLineY + 10 && hero.chipTop + Double(SipSize.paceChipHeight) > layout.goalLineY - 10
    }
    private var bottomTop: CGFloat { size.height - 84 - 120 }
    private var canPour: Bool { !voiceOver && !switchControl && !diving }
    /// The pace chip follows the preview while pouring (7.2).
    private var pace: PaceStatus {
        PaceLine.status(minuteOfDay: model.minuteOfDay, countedML: shownCounted, goalML: model.goalML,
                        wakeMinutes: model.profile.reminders.wakeMinutes, bedtimeMinutes: model.profile.reminders.bedtimeMinutes)
    }
    /// Hidden after three pours (7.2); a Gallery entry may pin it to the state its screen draws.
    /// It makes way for the undo toast, which may need its place.
    private var showsHint: Bool { (model.toast == nil || submerged) && (!canPour || (Gallery.launch?.pourHint ?? (pourCount < PourSession.hintPours))) }
    /// The "Hot day" chip shows weather data, so it needs the attribution beside it (G-08). By day the hot-day card carries
    /// that; in the morning and after the goal it is one more row, which a 667 pt screen has no room for (D-106).
    private var showsHeat: Bool { model.isHotDay && model.goal.hotDayML > 0 && (model.phase == .day || size.height >= 700) }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Grows past one screen and scrolls, so nothing truncates or hides under the tab bar.
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    header
                    // Stacked, the goal line and the hero no longer ride the scene, so any part of them can be over the
                    // water: they get a solid ground.
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        goalLink
                        heroBlock
                    }
                        .padding(.vertical, SipSpace.m)
                        .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
                        .environment(\.colorScheme, .light)
                        .padding(.horizontal, SipSpace.floatingMargin)
                    undoToast
                    middle
                    bottom
                    if showsHint { hint }
                }
                .padding(.top, 62 * size.height / 874)
                .padding(.bottom, 110)
                .frame(maxWidth: .infinity, minHeight: size.height, alignment: .top)
            } else {
                ScenePageLayout(scene: layout, hero: hero, bottomTop: bottomTop) {
                    header.layoutValue(key: Slot.self, value: .header)
                    goalLink.opacity(heroCrossesGoal ? 0 : 1).layoutValue(key: Slot.self, value: .goal)
                    heroBlock.layoutValue(key: Slot.self, value: .hero)
                    middle.layoutValue(key: Slot.self, value: .middle)
                    undoToast.layoutValue(key: Slot.self, value: .toast)
                    bottom.layoutValue(key: Slot.self, value: .bottom)
                    if showsHint { hint.layoutValue(key: Slot.self, value: .hint) }
                }
                .frame(height: size.height)
            }
        }
        .background(alignment: .top) { water }
        // Behind the chrome: S0203 draws the stream passing behind the pace chip and the goal label.
        .background(alignment: .topLeading) {
            if let pour {
                PourStream(from: CGPoint(x: size.width * 0.88, y: 0), surface: CGFloat(hero.waterline), finger: pourPoint,
                           cancelling: pour.overCancelZone, reduceMotion: reduceMotion)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topLeading) { pourChrome }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : SipMotion.rise, value: model.countedToday)
        .sensoryFeedback(trigger: haptic) { _, h in h.feedback }
        .onChange(of: scenePhase) { if scenePhase != .active { cancelPour() } }
        .onChange(of: diving) { if diving { cancelPour() } }
        .onChange(of: size.height, initial: true) { applyPreviewArgument() }
        .onChange(of: pour?.previewML ?? 0) { _, ml in previewML = ml }
    }

    // MARK: Chrome

    /// The goal label is the way to "Why this goal" (it was a link under the morning greeting; D-75).
    private var goalLink: some View {
        GoalLine(label: "Goal · \(model.fmt(model.goalML))", opensExplainer: true,
                 color: !typeSize.isAccessibilitySize && lighting.prefersWhiteText(atFraction: Double(layout.goalLineY / max(size.height, 1)))
                     ? .white.opacity(0.9) : SipColor.ink.opacity(0.75))
        .padding(.horizontal, 20)
    }

    /// M-02: the undo toast rests above the next-sip card (S0204), or under quick add when there is no room. It has its own
    /// place, so it never moves the cards. At accessibility sizes it floats above the tab bar instead.
    @ViewBuilder private var undoToast: some View {
        if let toast = model.toast, !submerged, !typeSize.isAccessibilitySize {
            UndoToast(toast: toast)
                .frame(maxWidth: 300).frame(maxWidth: .infinity)
                .padding(.horizontal, SipSpace.floatingMargin)
                .opacity(pour == nil ? 1 : 0.28)
                .accessibilityHidden(pour != nil)
        }
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s))
            : AnyLayout(HStackLayout(alignment: .top))
        return VStack(alignment: .leading, spacing: SipSpace.s) {
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today").sipText(.largeTitle).foregroundStyle(chromeInk).accessibilityAddTraits(.isHeader)
                Text(model.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .sipText(.body).foregroundStyle(headerNeedsGround ? SipColor.ink
                        : chromeInk.opacity(lighting.bestTextContrast(atFraction: 0.15) < 7 ? 1 : onDark ? 0.85 : 0.72))
                    .padding(.horizontal, headerNeedsGround ? 10 : 0).padding(.vertical, headerNeedsGround ? 2 : 0)
                    .background { if headerNeedsGround { Capsule().fill(.white.opacity(0.85)) } }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: SipSpace.s) }
            HStack(spacing: 0) {
                Button { model.moment = .askSip } label: {
                    Image(systemName: "sparkles").font(.body.weight(.semibold)).padding(.horizontal, 4).frame(minWidth: 44, minHeight: 40)
                }
                .accessibilityLabel("Ask Sip")
                .foregroundStyle(onDark ? Color.white : SipColor.action)
                FlameBadge(days: model.streak)
            }
            .padding(.leading, 4)
            .sipGlass(onDark ? .dark : .light, in: .capsule)
        }
            // S0210: one quiet line in a glass capsule under the date; nothing is blocked.
            if model.isOffline { OfflineBanner() }
        }
        .padding(.horizontal, SipSpace.l)
    }

    private var heroBlock: some View {
        let counted = shownCounted, goal = model.goalML
        let white = !typeSize.isAccessibilitySize && (hero.onWater || heroOnDark)
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s))
            : AnyLayout(HStackLayout(alignment: .center))
        // The row's top is the chip's top (134 pt above the waterline); -10 puts the number's cap top where the pack
        // draws it (6.3), since the text box carries the font's ascender above the digits.
        return VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 4 : -10) {
            row {
                HeroLabel(percent: goal > 0 ? min(999, counted * 100 / goal) : 0, remaining: model.fmt(max(0, goal - counted)),
                          onWater: white && !heroNeedsGround)
                    .padding(.horizontal, heroNeedsGround ? 10 : 0).padding(.vertical, heroNeedsGround ? 3 : 0)
                    // 0.95: over the night sky the label's grey computes to 4.35:1 on 0.85.
                    .background { if heroNeedsGround { Capsule().fill(.white.opacity(0.95)) } }
                if !typeSize.isAccessibilitySize { Spacer(minLength: SipSpace.s) }
                if model.phase == .night {
                    PaceChip(text: "Quiet until \(clock(model.profile.reminders.quietUntilMinutes))", tone: .warm)
                } else if showsHeat {
                    // S0208: on a hot day the chip states the reason for the raised goal.
                    PaceChip(text: "Hot day +\(model.fmt(model.goal.hotDayML))", tone: .warm)
                } else if let label = pace.label(in: model.unit) {
                    PaceChip(text: label).accessibilityIdentifier("04.pace")
                }
            }
            .frame(minHeight: SipSize.paceChipHeight)
            number(counted: counted, goal: goal, white: white)
        }
        .padding(.horizontal, 20)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func number(counted: Int, goal: Int, white: Bool) -> some View {
        switch model.profile.progressStyle {
        case .amount:
            HeroNumber(value: counted, unit: Units.suffix(model.unit), text: Units.number(counted, model.unit),
                       onWater: white, shadowOpacity: hero.shadowOpacity)
        case .percent:
            HeroNumber(value: goal > 0 ? counted * 100 / goal : 0, unit: "%", onWater: white, shadowOpacity: hero.shadowOpacity)
        case .glassesLeft:
            let glasses = Int((Double(max(0, goal - counted)) / Double(max(model.profile.glassML, 1))).rounded(.up))
            HeroNumber(value: glasses, unit: glasses == 0 ? "" : glasses == 1 ? "glass left" : "glasses left",
                       text: glasses == 0 ? "Done" : nil, onWater: white, shadowOpacity: hero.shadowOpacity)
        }
    }

    /// Greeting or night note, the status lines and the next-sip card, in the free band above or below the hero.
    private var middle: some View {
        VStack(alignment: .leading, spacing: SipSpace.cardGap) {
            switch model.phase {
            case .morning:
                // S0201, S0209: the greeting stands alone, the card sits lower with the cloud between them.
                // The opened light-day card needs that room on short phones, so it stands without the greeting.
                if !lightDayExpanded || !model.showLightDayCard { MorningGreeting(ink: heroInk).padding(.bottom, size.height < 700 ? 8 : 56) }
            case .goalDone:
                NightNote(ink: heroInk)
            case .night, .day:
                EmptyView()
            }
            if model.showLightDayCard { LightDayCard(expanded: $lightDayExpanded) }
            if model.streakAtRisk { StreakRiskBanner() }
            if model.safetyTripped { SafetyBanner() }
            switch model.phase {
            case .morning where !model.showLightDayCard:
                Button { firstGlass() } label: {
                    if model.minuteOfDay < 9 * 60, !model.reef.foundIDs.contains("clownFish") {
                        GlassCard(symbol: "fish.fill", title: "Log your first glass", subtitle: "A Clown Fish joins if you log before 9 AM")
                    } else {
                        GlassCard(symbol: "drop.fill", title: "Log your first glass", subtitle: "Starts today's water")
                    }
                }
                .buttonStyle(.plain)
                // The card does not print the amount; VoiceOver still says what a tap logs.
                .accessibilityLabel("Log your first glass, \(model.fmt(SipConfig.wakeUpGlassML.value))")
                .accessibilityIdentifier("16.firstGlass")
            case .day:
                // S0208 draws the hot-day card where the next-sip card goes; on a hot day the next sip moves to the
                // top of the dive, one scroll down (D-77).
                if showsHeat { HotDayNote() } else if let next = model.nextNudge { NextSipCard(nudge: next) }
            case .night:
                GlassCard(symbol: "moon.fill", title: "Your reef is asleep", subtitle: "A small glass by the bed is fine",
                          showsChevron: false)
            case .goalDone:
                GlassCard(symbol: "moon.fill", title: "Quiet until \(clock(model.profile.reminders.quietUntilMinutes))",
                          subtitle: "No reminders. A small glass by the bed is fine.", showsChevron: false)
            default:
                EmptyView()
            }
            // The "Hot day" chip shows weather data in these phases too, so the attribution goes with it (G-08).
            if showsHeat, model.phase == .morning || model.phase == .goalDone { WeatherNote() }
        }
        .padding(.horizontal, SipSpace.floatingMargin)
        // Inactive while the finger pours: dimmed, and out of the accessibility tree like disabled chrome.
        .opacity(pour == nil ? 1 : 0.28)
        .accessibilityHidden(pour != nil)
    }

    /// Quick add, just above the tab bar.
    private var bottom: some View {
        let stacked = typeSize.isAccessibilitySize
        let row = stacked ? AnyLayout(VStackLayout(spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))
        return row {
            quick(250, label: "Glass", id: "04.quickAdd250", at: 0.17)
            quick(500, label: "Bottle", id: "04.quickAdd500", at: 0.5)
            QuickAddButton(amount: "Other", label: "Tea, coffee…", dark: true) { model.moment = .log }
                .accessibilityIdentifier("04.other")
        }
        .opacity(pour == nil ? 1 : 0.28)
        .allowsHitTesting(pour == nil)
        .accessibilityHidden(pour != nil)
        .padding(.horizontal, SipSpace.floatingMargin)
    }

    /// The pour hint: above the cards when they sit under the hero, else under quick add (the layout decides).
    private var hint: some View {
        HStack(spacing: 6) {
            if canPour { Image(systemName: "hand.tap.fill").accessibilityHidden(true) }
            Text(canPour ? "Hold the water to pour" : "Use the buttons below to add a drink")
        }
            .sipText(.footnote).foregroundStyle(onDark ? Color.white.opacity(0.85) : Color.white)
            // A2-01: white on the day water above the cards measured 2.72:1, so by day it sits on dark glass (6.98:1
            // or better); the night water passes bare (9.52:1).
            .padding(.horizontal, onDark ? 0 : 12).frame(minHeight: onDark ? 0 : 28)
            .background { if !onDark { Capsule().fill(.clear).sipGlass(.dark, in: .capsule) } }
            .frame(maxWidth: .infinity)
            .opacity(pour == nil ? 1 : 0)
    }

    private func quick(_ ml: Int, label: String, id: String, at x: Double) -> some View {
        QuickAddButton(amount: "+\(Units.number(ml, model.unit))", label: label) { log(ml, at: x) }
            .accessibilityLabel("Log \(Units.spoken(ml, model.unit)) of water")
            .accessibilityHint("Adds to today")
            .accessibilityIdentifier(id)
    }

    // MARK: Water: tap to log, hold to pour

    /// The water below the waterline takes the tap and the hold; controls above it take their own touches.
    private var water: some View {
        let top = CGFloat(hero.waterline)
        return Color.clear
            .frame(height: max(0, size.height - 84 - top))
            .contentShape(.rect)
            .onTapGesture(coordinateSpace: .local) { p in
                guard pour == nil else { return }
                log(model.profile.glassML, at: p.x / max(size.width, 1))
            }
            .gesture(PourPress(enabled: canPour,
                               began: { beginPour(at: CGPoint(x: $0.x, y: $0.y + top)) },
                               moved: { movePour(to: CGPoint(x: $0.x, y: $0.y + top)) },
                               ended: { endPour(at: CGPoint(x: $0.x, y: $0.y + top)) },
                               cancelled: cancelPour))
            .padding(.top, top)
            .accessibilityElement()
            .accessibilityLabel("Hydration, \(Units.number(model.countedToday, model.unit)) of \(Units.spoken(model.goalML, model.unit)), \(model.percentToday) percent")
            .accessibilityHint("Double tap to log \(model.fmt(model.profile.glassML))")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { log(model.profile.glassML, at: 0.5) }
            .accessibilityAction(named: "Pour") { model.moment = .log }
            // The id keeps its first-build name so existing tests and the screen map still find the water (U-03).
            .accessibilityIdentifier("04.vessel")
    }

    /// The stream, the rings at the finger, the chip, and the "+250 ml" tags that float up after a log.
    private var pourChrome: some View {
        ZStack(alignment: .topLeading) {
            if let pour {
                VStack(spacing: 0) {
                    Text(pour.chipTitle(model.fmt)).sipText(.quickAdd).monospacedDigit().contentTransition(.numericText())
                        .foregroundStyle(SipColor.action)
                    Text(pour.chipSubtitle).sipText(.caption)
                }
                .foregroundStyle(SipColor.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
                .fixedSize()
                .position(x: min(max(pourPoint.x, 90), size.width - 90), y: max(pourPoint.y - 64, 40))
                .accessibilityIdentifier("04.pourChip")
            }
            ForEach(floats) { tag in FloatTagView(tag: tag) }
        }
        .allowsHitTesting(false)
    }

    // MARK: Actions

    private func log(_ ml: Int, at x: Double) {
        withAnimation(reduceMotion ? nil : SipMotion.rise) { _ = model.log(.water, volumeML: ml) }
        celebrateLog(ml, at: x)
    }

    private func firstGlass() { log(SipConfig.wakeUpGlassML.value, at: 0.5) }

    /// M-02: rings on the surface and a "+250 ml" tag; Low Power Mode skips the rings, Reduce Motion both.
    private func celebrateLog(_ ml: Int, at x: Double) {
        guard !reduceMotion else { return }
        if ReefWorld.frameInterval == nil { world.ripple(atFraction: x) }
        let tag = FloatTag(text: "+\(model.fmt(ml))", point: CGPoint(x: x * size.width, y: CGFloat(layout.hero(progress: model.progressToday).waterline) - 12))
        floats.append(tag)
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            floats.removeAll { $0.id == tag.id }
        }
    }

    private func beginPour(at p: CGPoint) {
        guard canPour, pour == nil else { return }
        pour = PourSession()
        pourPoint = p
        haptic = haptic.next(.arm)
        pourTask = Task { @MainActor in
            var last = ContinuousClock.now
            while !Task.isCancelled, pour != nil {
                try? await Task.sleep(for: .milliseconds(16))
                let now = ContinuousClock.now
                let dt = Double((now - last).components.attoseconds) / 1e18 + Double((now - last).components.seconds)
                last = now
                guard var s = pour else { break }
                let step = s.advance(by: dt)
                pour = s
                if step.reachedLimit { haptic = haptic.next(.limit) } else if step.ticks > 0 { haptic = haptic.next(.tick(s.amount)) }
            }
        }
    }

    private func movePour(to p: CGPoint) {
        guard var s = pour else { return }
        pourPoint = p
        let over = p.y < CGFloat(layout.hero(progress: shownProgress).waterline) || p.y > bottomTop
        if over != s.overCancelZone {
            s.overCancelZone = over
            pour = s
        }
    }

    private func endPour(at p: CGPoint) {
        movePour(to: p)
        guard let s = pour else { return }
        stopPour()
        switch s.release {
        case .log(let ml):
            pourCount += 1
            log(ml, at: p.x / max(size.width, 1))
        case .cancelled:
            haptic = haptic.next(.cancel)
        case .cancelSilently:
            break
        }
    }

    /// A system gesture, a second touch, the app leaving the foreground or a dive: nothing is logged.
    private func cancelPour() {
        guard pour != nil else { return }
        stopPour()
        haptic = haptic.next(.cancel)
    }

    private func stopPour() {
        pourTask?.cancel()
        pourTask = nil
        withAnimation(reduceMotion ? nil : SipMotion.rise) { pour = nil }
    }

    /// The Gallery still of S0203 (or `-SipPourPreview <seconds>`): a pour held mid-way.
    private func applyPreviewArgument() {
        // 1.8 s pours 180 ml, the amount S0203 draws.
        let held = Gallery.todayStill == .pour ? 1.8 : LaunchOptions.arguments?.double(forKey: "SipPourPreview") ?? 0
        guard held > 0, pour == nil, size.height > 0 else { return }
        var s = PourSession()
        _ = s.advance(by: held)
        pour = s
        pourPoint = CGPoint(x: size.width * 0.4, y: CGFloat(layout.hero(progress: shownProgress).waterline) + 206)
    }
}

/// Which part of the first page a subview is.
private enum Slot: LayoutValueKey {
    enum Role { case header, goal, hero, middle, toast, bottom, hint }
    static let defaultValue = Role.middle
}

/// Header at the top, goal line at the goal height, hero on the waterline, quick add above the tab bar, and the
/// middle stack in whichever free band holds it: under the hero, else under the header `[derived]` (D-37).
private struct ScenePageLayout: Layout {
    let scene: SceneLayout
    let hero: SceneLayout.Hero
    let bottomTop: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let k = bounds.height / 874
        let width = ProposedViewSize(width: bounds.width, height: nil)
        func height(_ v: LayoutSubview) -> CGFloat { v.sizeThatFits(width).height }
        func put(_ v: LayoutSubview, _ y: CGFloat) {
            v.place(at: CGPoint(x: bounds.minX, y: bounds.minY + y), proposal: width)
        }
        let heroView = subviews.first { $0[Slot.self] == .hero }
        // The hero row starts at the chip's top, the tallest thing in it (6.3).
        let heroTop = CGFloat(hero.chipTop)
        let heroBottom = heroTop + (heroView.map(height) ?? 0)
        let (belowTop, belowBottom) = (heroBottom + 16, bottomTop - 12)
        let headerBottom = CGFloat(scene.dateLineBottom)
        let middleHeight = subviews.first { $0[Slot.self] == .middle }.map(height) ?? 0
        let middleBelow = belowBottom - belowTop >= middleHeight
        let bottomHeight = subviews.first { $0[Slot.self] == .bottom }.map(height) ?? 0
        let toastHeight = subviews.first { $0[Slot.self] == .toast }.map(height) ?? 0
        // The top of what stands under the hero: the cards, then the toast or the hint on them.
        let cardsTop = middleBelow && middleHeight > 0 ? belowBottom - middleHeight - 12 : belowBottom
        let toastBelow = cardsTop - toastHeight >= belowTop
        // Under quick add it must end above the tab bar, which takes 83 pt. On a short screen with large text it does not
        // fit there either, and stands on the next-sip card for its 10 seconds.
        let underQuickAdd = bottomTop + bottomHeight + 4
        let toastFallback = underQuickAdd + toastHeight <= bounds.height - 83 ? underQuickAdd : belowBottom - toastHeight
        for v in subviews {
            switch v[Slot.self] {
            case .header: put(v, 62 * k)
            // Centred on the goal height, line and label on one row.
            case .goal: put(v, CGFloat(scene.goalLineY) - height(v) / 2)
            case .hero: put(v, heroTop)
            case .bottom: put(v, bottomTop)
            case .middle:
                let h = middleHeight
                if middleBelow {
                    put(v, belowBottom - h)
                } else {
                    // Above the hero: 72 pt under the date line as S0201 draws the greeting, moving up toward the
                    // header (never closer than 16 pt) on short screens so it clears the hero label.
                    put(v, max(headerBottom + 16, min(headerBottom + 72 * k, heroTop - 12 - h)))
                }
            case .toast:
                // No room between the hero and the cards at some water levels: then under quick add, where the hint stood.
                put(v, toastBelow ? cardsTop - toastHeight : toastFallback)
            case .hint:
                // S0202 draws it just above the cards; S0201, with the cards up top, under quick add.
                let h = height(v)
                let aboveCards = cardsTop - h
                put(v, middleBelow && aboveCards >= belowTop ? aboveCards : bottomTop + bottomHeight + 16)
            }
        }
    }
}

// MARK: - Below the surface (M-06)

/// What scrolls in once the view is under the surface: the hot-day card, today's mix, today's sips.
private struct TodayDive: View {
    @Binding var editing: DrinkEntry?
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.cardGap) {
            if model.isHotDay {
                if model.phase == .day, model.goal.hotDayML > 0, let next = model.nextNudge { NextSipCard(nudge: next) }
                HeatDayCard()
            }
            if model.nudgesPaused, model.phase == .day, !model.safetyTripped { PausedCard() }
            if Set(model.todayEntries.map(\.kind.mixGroup)).count > 1 { TodayMixCard() }
            sips
        }
        .padding(.top, 80)
    }

    @ViewBuilder private var sips: some View {
        let entries = Array(model.todayEntries.reversed())
        if !entries.isEmpty {
            // White on the deep water, as S0206 draws it (measured in the contrast probe).
            let stacked = typeSize.isAccessibilitySize
            let row = stacked ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            row {
                Text("Today's sips").sipText(.button).accessibilityAddTraits(.isHeader)
                if !stacked { Spacer() }
                NavigationLink("See your day", value: Route.day(model.todayKey)).sipText(.chip).minTapTarget()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, stacked ? 12 : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            // A2-01: bare white on the day dive measured 3.80:1, so the heading sits on dark glass.
            .background {
                let shape = RoundedRectangle(cornerRadius: stacked ? SipRadius.glassCard : 18)
                shape.fill(.clear).sipGlass(.dark, in: shape).frame(height: stacked ? nil : 36)
            }
            // The link's 44 pt row is mostly empty target: pull it up so the heading's text sits where S0206 sets it.
            .padding(.top, stacked ? 0 : -16).padding(.bottom, stacked ? 0 : -8)
            VStack(spacing: SipSpace.s) {
            ForEach(entries) { entry in
                Button { editing = entry } label: {
                    EntryRow(entry: entry)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 56)
                        .sipGlass(.light, in: .rect(cornerRadius: SipRadius.listCard))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Edit", systemImage: "pencil") { editing = entry }
                    Button("Delete", systemImage: "trash", role: .destructive) { model.delete(entry.id) }
                }
            }
            }
        } else if model.phase == .day {
            // 42: never a blank list.
            VStack(spacing: SipSpace.m) {
                EmptyStateView(symbol: "drop", title: "Your first sip awaits", message: "Log a glass, or scan a bottle instead.",
                               actionTitle: "Log a glass") { model.log(.water, volumeML: 250) }
                Button("Scan a bottle instead") { model.moment = .scan }.buttonStyle(.sipSecondary)
            }
            .padding(SipSpace.l)
            .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
        }
    }
}

/// M-06: the header folds into one glass bar with the title, the total and the percent.
private struct CollapsedHeader: View {
    let lighting: SceneLighting
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: SipSpace.m) {
            // At accessibility sizes the two numbers need the row.
            if !typeSize.isAccessibilitySize {
                Text("Today").sipText(.button).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            Text(model.fmt(model.countedToday)).sipText(.chip).monospacedDigit()
            Text("\(model.percentToday)%").sipText(.chip).monospacedDigit().foregroundStyle(SipColor.action)
        }
        .foregroundStyle(SipColor.ink)
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .sipGlass(.light, in: .rect(cornerRadius: SipRadius.collapsedHeader))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("04.collapsedHeader")
    }
}

// MARK: - Morning and night text

/// S0201: the greeting, with the name when there is one. The early-bird line lives on the first-glass card and the
/// goal's "Why" on the goal label (D-75).
private struct MorningGreeting: View {
    let ink: Color
    @Environment(AppModel.self) private var model

    var body: some View {
        let name = model.profile.displayName.trimmingCharacters(in: .whitespaces)
        Text(name.isEmpty ? greeting : "\(greeting), \(name)").sipText(.sectionTitle).foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 4)
    }

    /// The card shows until the first log, which can be late in the day.
    private var greeting: String {
        switch model.minuteOfDay {
        case ..<(12 * 60): "Good morning"
        case ..<(17 * 60): "Good afternoon"
        default: "Good evening"
        }
    }
}

/// The weather attribution (G-08, DD-14) on a light scrim behind the small text (A2-01), kept to the text's height;
/// the link keeps its 44 pt target.
private struct WeatherNote: View {
    var body: some View {
        WeatherAttribution()
            .padding(.horizontal, 10)
            .background { Capsule().fill(.white.opacity(0.9)).frame(height: 24) }
            .environment(\.colorScheme, .light)
    }
}

/// S0208: the weather attribution over the hot-day card, on days when the heat raised the goal. The card opens
/// "Why this goal", the link the hot-day line used to carry.
private struct HotDayNote: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // -6: the attribution's 44 pt row is mostly empty target; its text sits 16 pt over the card, as S0208 draws it.
        VStack(alignment: .leading, spacing: -6) {
            WeatherNote()
            NavigationLink(value: Route.goalExplainer) {
                GlassCard(symbol: "sun.max.fill", title: "Hot day, \(Int((model.todayWeather?.maxTempC ?? 0).rounded()))° at peak",
                          subtitle: "Most of the extra lands this afternoon", accent: SipColor.warmth)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows why your goal is higher today")
        }
    }
}

/// S0207: the goal is done and the reef is asleep.
private struct NightNote: View {
    let ink: Color
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("Goal done. Rest easy.").sipText(.sectionTitle).foregroundStyle(ink)
            Text("Your reef is asleep. \(model.fishToday) fish, \(model.reef.corals) coral\(model.reef.corals == 1 ? "" : "s").")
                .sipText(.body).foregroundStyle(ink.opacity(0.85))
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Pour pieces

/// One haptic event; the count makes each a new trigger (7.4).
private struct PourHaptic: Equatable {
    enum Kind: Equatable { case arm, tick(Int), limit, cancel }
    let kind: Kind
    let count: Int

    func next(_ kind: Kind) -> PourHaptic { PourHaptic(kind: kind, count: count + 1) }

    var feedback: SensoryFeedback? {
        switch kind {
        case .arm, .cancel: .impact(weight: .light)
        case .tick(let ml): .impact(flexibility: .soft, intensity: PourSession.tickIntensity(amount: ml))
        case .limit: .impact(flexibility: .rigid)
        }
    }
}

/// The hold: UIKit's long press gives the finger's place at arming and a cancel for system gestures.
private struct PourPress: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let began: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let ended: (CGPoint) -> Void
    let cancelled: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let g = UILongPressGestureRecognizer()
        g.minimumPressDuration = PourSession.armDelay
        g.allowableMovement = PourSession.armSlop
        return g
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let p = context.converter.localLocation
        switch recognizer.state {
        case .began: began(p)
        case .changed: moved(p)
        case .ended: ended(p)
        case .cancelled, .failed: cancelled()
        default: break
        }
    }
}

/// S0203: a stream falls near the right edge to the surface with a small splash; rings pulse at the finger.
private struct PourStream: View {
    let from: CGPoint
    let surface: CGFloat
    let finger: CGPoint
    let cancelling: Bool
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: ReefWorld.frameInterval, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                if !cancelling, !reduceMotion {
                    var stream = Path()
                    let wobble = CGFloat(sin(t * 9)) * 1.5
                    stream.move(to: CGPoint(x: from.x - 5, y: from.y))
                    stream.addCurve(to: CGPoint(x: from.x - 3 + wobble, y: surface), control1: CGPoint(x: from.x - 8, y: surface * 0.4),
                                    control2: CGPoint(x: from.x - 4, y: surface * 0.8))
                    stream.addLine(to: CGPoint(x: from.x + 3 + wobble, y: surface))
                    stream.addCurve(to: CGPoint(x: from.x + 5, y: from.y), control1: CGPoint(x: from.x + 4, y: surface * 0.8),
                                    control2: CGPoint(x: from.x + 8, y: surface * 0.4))
                    stream.closeSubpath()
                    ctx.fill(stream, with: .linearGradient(Gradient(colors: [Color(hex: 0xBFEFFF).opacity(0.5), Color(hex: 0x58CBF8).opacity(0.9)]),
                                                         startPoint: from, endPoint: CGPoint(x: from.x, y: surface)))
                    // The splash ring where the stream meets the surface.
                    let splash = CGRect(x: from.x - 16, y: surface - 4, width: 32, height: 8)
                    ctx.stroke(Path(ellipseIn: splash), with: .color(.white.opacity(0.85)), lineWidth: 1.5)
                    ctx.stroke(Path(ellipseIn: splash.insetBy(dx: -8, dy: -2.5)), with: .color(.white.opacity(0.4)), lineWidth: 1)
                    for i in 0..<5 {
                        let a = Double(i) / 5 * .pi + t * 3
                        let r = CGFloat(10 + 6 * sin(t * 6 + Double(i)))
                        let p = CGPoint(x: from.x + CGFloat(cos(a)) * r, y: surface - abs(CGFloat(sin(a))) * r * 0.8)
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(.white.opacity(0.8)))
                    }
                }
                // The finger's own disc, with the rings pulsing out from it.
                let disc = CGRect(x: finger.x - 22, y: finger.y - 22, width: 44, height: 44)
                ctx.fill(Path(ellipseIn: disc), with: .color(.white.opacity(cancelling ? 0.15 : 0.3)))
                ctx.stroke(Path(ellipseIn: disc), with: .color(.white.opacity(cancelling ? 0.4 : 0.9)), lineWidth: 2)
                for i in 0..<2 {
                    let k = reduceMotion ? 0.5 : (t * 1.2 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                    let r = CGFloat(18 + 42 * k)
                    ctx.stroke(Path(ellipseIn: CGRect(x: finger.x - r, y: finger.y - r, width: r * 2, height: r * 2)),
                               with: .color(.white.opacity((cancelling ? 0.35 : 0.8) * (1 - k))), lineWidth: 2)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// "+250 ml" floats up from the surface and fades (M-02).
private struct FloatTag: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let point: CGPoint
}

private struct FloatTagView: View {
    let tag: FloatTag
    @State private var risen = false

    var body: some View {
        Text(tag.text).sipText(.chip).monospacedDigit().foregroundStyle(SipColor.ink)
            .padding(.horizontal, 10).frame(minHeight: 28)
            .background(.white.opacity(0.9), in: .capsule)
            .fixedSize()
            .position(x: tag.point.x, y: tag.point.y - (risen ? 56 : 0))
            .opacity(risen ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.85)) { risen = true } }
            .accessibilityHidden(true)
    }
}
