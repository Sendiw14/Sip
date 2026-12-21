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
    @State private var textShown = false
    @State private var coral = 0.0
    @State private var burstStart: Date?
    @State private var shown = false
    @State private var haptics = FloodHaptics()

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let lowPower = ReefWorld.frameInterval != nil
            ZStack {
                SceneView(camera: .surface, progress: 1, flood: flood, lighting: world.fixedLighting ?? LightingClock.lighting(minute: model.minuteOfDay, appearance: model.profile.appearance, hotDay: model.isHotDay), corals: model.reef.corals)
                // The flooded top is the brightest water; a deep veil under the text keeps it at 4.5:1 (U-08).
                LinearGradient(stops: [.init(color: SipColor.deep.opacity(0.9), location: 0), .init(color: SipColor.deep.opacity(0.75), location: 0.42),
                                       .init(color: .clear, location: 0.7)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(textShown ? 1 : 0)
                if let burstStart, !reduceMotion, !lowPower { BubbleBurst(start: burstStart) }
                coralBloom(size: size)
                VStack(spacing: SipSpace.m) {
                    Spacer().frame(height: 120 * size.height / 874)
                    Text("GOAL REACHED · \(celebration.reachedAt.formatted(date: .omitted, time: .shortened))")
                        .sipText(.tag).tracking(1).foregroundStyle(.white)
                    Text(Units.number(celebration.countedML, model.unit))
                        .sipText(.floodNumber).monospacedDigit().foregroundStyle(.white)
                        .minimumScaleFactor(0.5).lineLimit(1)
                        .accessibilityLabel("\(celebration.countedML) millilitres today")
                    Text(model.unit == .ml ? "millilitres today" : "ounces today").sipText(.button).foregroundStyle(.white)
                        .accessibilityHidden(true)
                    Text(streakLine).sipText(.body).foregroundStyle(.white).multilineTextAlignment(.center)
                    Spacer()
                    VStack(spacing: SipSpace.m) {
                        Button("See your reef") {
                            model.selectedTab = .reef
                            close()
                        }
                        .buttonStyle(SipButtonStyle(kind: .onScene))
                        Button("Done") { close() }
                            .sipText(.button).foregroundStyle(.white).frame(minWidth: 88, minHeight: 44)
                    }
                    .padding(.bottom, 40)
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

    /// The new colony grows from its base with a little overshoot, a soft light behind it.
    private func coralBloom(size: CGSize) -> some View {
        let width = 150 * size.width / 402
        return ZStack {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.45), .white.opacity(0)], center: .center, startRadius: 0, endRadius: width))
                .frame(width: width * 2, height: width * 2)
                .opacity(coral)
            if let image = ArtStore.shared.image(SceneView.colonyName(day: max(model.reef.corals, 1)), width: width, scale: 3) {
                image.resizable().scaledToFit().frame(width: width)
                    .scaleEffect(coral, anchor: .bottom)
            }
        }
        // Base on the sand, under the buttons' band, as S0205 grows it.
        .position(x: size.width / 2, y: size.height * 0.80 - width * 0.6)
        .accessibilityHidden(true)
    }

    private var streakLine: String {
        let s = celebration.streak
        return s > 1 ? "\(s)-day streak. A new coral just bloomed in your reef." : "A new coral just bloomed in your reef."
    }

    private func play() async {
        if reduceMotion {
            flood = 1
            coral = 1
            withAnimation(.easeInOut(duration: 0.4)) { shown = true; textShown = true }
            haptics.play()
            return
        }
        shown = true
        haptics.play()
        withAnimation(.easeIn(duration: 0.6)) { flood = 1 }
        try? await Task.sleep(for: .seconds(0.4))
        burstStart = .now
        withAnimation(.easeOut(duration: 0.8)) { textShown = true }
        try? await Task.sleep(for: .seconds(0.4))
        withAnimation(.spring(duration: 1.0, bounce: 0.35)) { coral = 1 }
        // The burst is over by 1.4 s; removing it stops its timeline, so the resting flood draws nothing (section 10).
        try? await Task.sleep(for: .seconds(1.1))
        burstStart = nil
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
