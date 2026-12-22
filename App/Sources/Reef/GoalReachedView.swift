import CoreHaptics
import SipCore
import SwiftUI

/// M-07 goal flood (upgrade prompt 7.3, S0205), once per day on the first crossing of the goal (the model decides).
/// About 2.4 s: the water rises over the top, bubbles burst upward, the header gives way to the goal, the new coral
/// grows from the sand with a bloom behind it, then it rests on "See your reef" and "Done".
/// Reduce Motion: no rise and no bubbles; it cross-fades to the resting state with the coral already there.
struct GoalReachedView: View {
    let celebration: Celebration
    @Environment(AppModel.self) private var model
    @Environment(ReefWorld.self) private var world
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flood = 0.0
    /// Low Power Mode only: the still garden fading in over the risen water.
    @State private var garden = 0.0
    @State private var risen = false
    @State private var textShown = false
    @State private var coral = 0.0
    @State private var burstStart: Date?
    @State private var shown = false
    @State private var haptics = FloodHaptics()
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let lowPower = ReefWorld.frameInterval != nil
            ZStack {
                // The camera dives with the rise and rests in the garden, so the flood ends on the sand and reef S0205
                // draws. The newest colony is left to the bloom below, which grows it in place of its garden slot. In Low Power the
                // water rises on a still camera and the garden fades in over it: a moving camera redraws the still layers
                // on every frame.
                let corals = max(model.reef.corals - 1, 0)
                if lowPower {
                    if !risen { SceneView(camera: .surface, progress: 1, flood: flood, lighting: lighting, corals: corals) }
                    SceneView(camera: .garden, lighting: lighting, corals: corals).opacity(garden)
                } else {
                    SceneView(camera: .dive(flood), progress: 1, flood: flood, lighting: lighting, corals: corals)
                }
                // The flooded top is the brightest water; a deep veil under the text keeps it at 4.5:1 (U-08). At
                // accessibility sizes the text runs down over the new coral, so the veil covers that too.
                let tall = typeSize.isAccessibilitySize
                if tall { coralBloom(size: size, insets: proxy.safeAreaInsets) }
                LinearGradient(stops: [.init(color: SipColor.deep.opacity(0.9), location: 0),
                                       .init(color: SipColor.deep.opacity(tall ? 0.85 : 0.75), location: tall ? 0.75 : 0.42),
                                       .init(color: .clear, location: tall ? 0.95 : 0.7)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(textShown ? 1 : 0)
                if let burstStart, !reduceMotion, !lowPower { BubbleBurst(start: burstStart) }
                if !tall { coralBloom(size: size, insets: proxy.safeAreaInsets) }
                VStack(spacing: SipSpace.m) {
                    Spacer().frame(height: 100 * size.height / 874)
                    Text("GOAL REACHED · \(celebration.reachedAt.formatted(date: .omitted, time: .shortened))")
                        .sipText(.tag).tracking(1).foregroundStyle(.white).multilineTextAlignment(.center)
                    Text(Units.number(celebration.countedML, model.unit))
                        .sipText(.floodNumber).monospacedDigit().foregroundStyle(.white)
                        .minimumScaleFactor(0.5).lineLimit(1)
                        .accessibilityLabel("\(Units.spoken(celebration.countedML, model.unit)) today")
                        .padding(.top, -7)
                    Text("\(model.unit.displayName.lowercased()) today").sipText(.button).foregroundStyle(.white)
                        .accessibilityHidden(true)
                        .padding(.top, -23)
                    Text(streakLine).sipText(.body).foregroundStyle(.white).multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                    Spacer()
                    VStack(spacing: SipSpace.m) {
                        Button("See your reef") {
                            model.selectedTab = .reef
                            close()
                        }
                        .buttonStyle(.sipPrimary)
                        // On the sand: ink by day, white when the night garden darkens it.
                        Button { close() } label: {
                            Text("Done").sipText(.button).foregroundStyle(nightSand ? Color.white : SipColor.ink.opacity(0.75))
                                .frame(minWidth: 88, minHeight: 44).contentShape(.rect)
                        }
                    }
                    // S0205: Done sits 29 pt over the bottom edge, on the sand.
                    .padding(.bottom, 29)
                }
                .padding(.horizontal, SipSpace.margin)
                // Fish swim through the water behind the text; a soft shadow keeps it readable over them.
                .shadow(color: SipColor.abyss.opacity(0.35), radius: 6)
                .opacity(textShown ? 1 : 0)
            }
            .ignoresSafeArea()
        }
        .opacity(shown ? 1 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("screen.23")
        .task { await play() }
    }

    private var lighting: SceneLighting {
        world.fixedLighting ?? LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: model.isHotDay)
    }

    /// The night garden's sand is dark enough that the Done link turns white.
    private var nightSand: Bool { lighting.prefersWhiteText(atFraction: 0.1) }

    /// The new colony grows from its base on the sand with a little overshoot, a soft light behind it (S0205).
    private func coralBloom(size: CGSize, insets: EdgeInsets) -> some View {
        let width = 180 * size.width / 402
        return ZStack {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.45), .white.opacity(0)], center: .center, startRadius: 0, endRadius: width))
                .frame(width: width * 2, height: width * 2)
                .opacity(coral)
            if let image = ArtStore.shared.image(SceneView.colonyName(day: max(model.reef.corals, 1)), width: width, scale: 3) {
                image.resizable().scaledToFit().frame(width: width)
                    .scaleEffect(coral, anchor: .bottom)
                    .frame(width: width * 2, height: width * 2, alignment: .bottom)
            }
        }
        // Base on the sand at 730 of 874, as S0205 roots it. The stack ignores the safe area, so its frame is the
        // whole screen, taller than the reader's size; 751 is 730 corrected by what the capture measured.
        .position(x: size.width / 2, y: (size.height + insets.top + insets.bottom) * 751 / 874 - width)
        .accessibilityHidden(true)
    }

    private var streakLine: String {
        let s = celebration.streak
        return s > 1 ? "\(s)-day streak. A new coral just bloomed in your reef." : "A new coral just bloomed in your reef."
    }

    private func play() async {
        if reduceMotion {
            flood = 1
            garden = 1
            risen = true
            coral = 1
            withAnimation(.easeInOut(duration: 0.4)) { shown = true; textShown = true }
            haptics.play()
            return
        }
        shown = true
        haptics.play()
        withAnimation(.easeIn(duration: 0.6)) { flood = 1 }
        withAnimation(.easeInOut(duration: 0.4).delay(0.5)) { garden = 1 }
        try? await Task.sleep(for: .seconds(0.4))
        burstStart = .now
        withAnimation(.easeOut(duration: 0.8)) { textShown = true }
        try? await Task.sleep(for: .seconds(0.4))
        withAnimation(.spring(duration: 1.0, bounce: 0.35)) { coral = 1 }
        // The burst is over by 1.4 s; removing it stops its timeline, so the resting flood draws nothing (section 10).
        try? await Task.sleep(for: .seconds(1.1))
        burstStart = nil
        risen = true
    }

    private func close() {
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.35)) { shown = false }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.15 : 0.35))
            model.celebration = nil
        }
    }
}

/// Three rising transients at 0, 0.18 and 0.36 s, then a 0.4 s soft decay `[sample]` (7.3). Unverified on a phone (U-10).
@MainActor
private final class FloodHaptics {
    private var engine: CHHapticEngine?

    func play() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            try engine.start()
            self.engine = engine
            var events = zip([0.0, 0.18, 0.36], [0.5, 0.7, 1.0]).map { time, power in
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(power)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5),
                ], relativeTime: time)
            }
            events.append(CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
            ], relativeTime: 0.4, duration: 0.4))
            let decay = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0.4, value: 1), .init(relativeTime: 0.8, value: 0),
            ], relativeTime: 0)
            let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameterCurves: [decay]))
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            engine = nil
        }
    }
}

/// Bubbles burst upward from the bottom for 1.2 s (7.3 step 2).
private struct BubbleBurst: View {
    let start: Date

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { ctx, size in
                guard elapsed < 1.4 else { return }
                for i in 0..<40 {
                    var rng = SeededRandom(seed: UInt64(i))
                    let delay = rng.range(0, 0.4)
                    let t = max(0, elapsed - delay) / 1.0
                    guard t > 0, t < 1 else { continue }
                    let x = rng.range(0, size.width) + sin(t * 8 + Double(i)) * 6
                    let y = size.height + 20 - t * size.height * rng.range(0.6, 1.0)
                    let r = rng.range(3, 10)
                    ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                               with: .color(.white.opacity(0.85 * (1 - t))), lineWidth: 1.5)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
