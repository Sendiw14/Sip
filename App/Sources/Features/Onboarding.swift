import SipCore
import SwiftUI

/// 01a, 02, 03, 13, 14, 15. The step is stored, so a relaunch resumes where the person left (G-02).
/// Every step sits on one shared water scene (S0101 to S0107): the water rises from the splash into Welcome
/// and stays put through the set-up steps, so no step change cuts the scene.
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var world = ReefWorld.fromLaunchArguments()

    /// Raw values are stored; `sync` was added last so saved steps keep their meaning.
    private enum Step: Int { case splash, welcome, goal, permissions, plan, sync }

    var body: some View {
        let step = Step(rawValue: model.profile.onboardingStep) ?? .splash
        ZStack {
            SceneView(camera: .surface, progress: step == .splash ? Self.splashLevel : Self.pageLevel,
                      lighting: Self.lighting(step), corals: 4)
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.1), value: step)
            switch step {
            case .splash: SplashIntroView { go(.welcome) }
            case .welcome: WelcomeView { go(.goal) }
            case .goal: GoalSetupView(onBack: { go(.welcome) }) { go(.permissions) }
            case .permissions: PermissionsPrimerView(onBack: { go(.goal) }) { go(.sync) }
            case .sync: SyncChoiceView(onBack: { go(.permissions) }) { go(.plan) }
            case .plan: PlanSummaryView { model.finishOnboarding() }
            }
        }
        .environment(world)
        .animation(.easeInOut(duration: 0.3), value: model.profile.onboardingStep)
        // Sample fish show what the reef becomes; the plan step shows the egg the first fish hatches from.
        .onChange(of: step, initial: true) { _, step in
            world.sync(fishCount: step == .splash || step == .plan ? 0 : 4, foundIDs: ["blueTang", "clownFish", "goldenKoi"])
        }
    }

    /// Where the water stands: low under the splash wordmark, higher behind every later step (S0101, S0102 to S0107).
    static let splashLevel = 0.29
    static let pageLevel = 0.56

    /// The day sky. The splash, permissions and iCloud steps draw no cloud where the scene's cloud would sit
    /// (S0101, S0104, S0106), and there it would cross the wordmark or the text.
    private static func lighting(_ step: Step) -> SceneLighting {
        var day = SceneLighting.day
        if [.splash, .permissions, .sync].contains(step) { day.cloudOpacity = 0 }
        return day
    }

    private func go(_ step: Step) {
        model.updateProfile { $0.onboardingStep = step.rawValue }
    }
}

// MARK: - Shared onboarding chrome

/// Four set-up steps (S0103 to S0107); the current one is the long dot.
struct OnboardingTopBar: View {
    var onBack: (() -> Void)?
    let index: Int

    var body: some View {
        ZStack {
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(i == index ? SipColor.action : SipColor.action.opacity(0.25))
                        .frame(width: i == index ? 22 : 7, height: 7)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .accessibilityElement()
            .accessibilityLabel("Step \(index + 1) of 4")
            HStack {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(SipColor.ink)
                    .sipGlass(.light, in: .circle)
                    .accessibilityLabel("Back")
                }
                Spacer()
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, SipSpace.floatingMargin)
        // S0103 to S0107 draw the back button at y 58, 4 pt into the top safe area.
        .padding(.top, -4)
    }
}

/// A step's title and line on the sky.
struct OnboardingHeading: View {
    /// A line break in the title puts it where the pack breaks it; the system would balance the lines.
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            // 30 pt as S0103 to S0107 draw it (5.2 lists 28; D-74).
            Text(title).sipText(.pageTitle).foregroundStyle(SipColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(detail).sipText(.body).foregroundStyle(SipColor.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The white button and the small line under it, on deep water.
struct OnboardingFooter: View {
    let title: String
    var id: String?
    var note: String?
    let action: () -> Void

    var body: some View {
        VStack(spacing: SipSpace.m) {
            Button(title, action: action)
                .buttonStyle(.sipOnScene)
                .accessibilityIdentifier(id ?? "")
            if let note {
                Text(note).sipText(.caption).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, SipSpace.margin)
        .padding(.bottom, SipSpace.m)
        .onboardingScrim()
    }
}

/// A step's scrolling content, pushed to the bottom of the space when it fits, so cards sit in the water
/// just above the footer as the pack draws them (S0104, S0107). Larger text scrolls instead.
struct OnboardingBottomScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content }
                    .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

extension View {
    /// Deepens the water behind the footer, so white text stays readable over sand and coral (U-08).
    func onboardingScrim() -> some View {
        background(alignment: .bottom) {
            LinearGradient(colors: [.clear, Color(hex: 0x06204F).opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .padding(.top, -SipSpace.xxl)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - 01a Splash

/// M-15 (S0101): a drop falls, hits the surface, rings spread and the wordmark settles; then the water rises into
/// Welcome. The first frame is the launch screen's colour, which fades as the scene shows (D-49). A tap skips.
/// Reduce Motion: no drop or rings, the wordmark fades in. Stills hold the settled frame.
struct SplashIntroView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ReefWorld.self) private var world
    @State private var begin = Date()
    @State private var impacts = 0

    private static let length = 1.6
    private static let impactAt = 0.6

    var body: some View {
        let still = world.fixedTime != nil
        GeometryReader { proxy in
            let size = proxy.size
            let surface = SceneView.layout(size).waterline(progress: OnboardingFlow.splashLevel)
            TimelineView(.animation(paused: still || reduceMotion)) { timeline in
                let t = still ? Self.length : timeline.date.timeIntervalSince(begin)
                ZStack {
                    if still { poster(surface: surface, width: size.width) }
                    else if !reduceMotion { drop(t, surface: surface, width: size.width) }
                    wordmark(t)
                        .position(x: size.width / 2, y: surface * 0.56)
                    Color("LaunchBackground")
                        .opacity(still ? 0 : max(0, 1 - t / 0.3))
                        .allowsHitTesting(false)
                }
            }
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: onFinish)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: impacts)
        .accessibilityElement()
        .accessibilityLabel("Sip")
        .accessibilityIdentifier("screen.01a")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to continue")
        .task {
            guard !still else { return }
            begin = .now
            if !reduceMotion {
                try? await Task.sleep(for: .seconds(Self.impactAt))
                impacts += 1
                try? await Task.sleep(for: .seconds(Self.length - Self.impactAt))
            } else {
                try? await Task.sleep(for: .seconds(Self.length))
            }
            // A tap may have skipped the splash already; a late finish would send the flow back to Welcome.
            guard !Task.isCancelled else { return }
            onFinish()
        }
    }

    private func wordmark(_ t: Double) -> some View {
        // Fades in after the impact and settles from slightly large.
        let k = reduceMotion ? min(1, t / 0.4) : min(1, max(0, (t - 0.7) / 0.4))
        let settle = 1 - pow(1 - k, 3)
        return Text("sip")
            .sipText(SipTextStyle(size: 112, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
            .foregroundStyle(SipColor.action)
            .opacity(k)
            .scaleEffect(reduceMotion ? 1 : 1.06 - 0.06 * settle)
    }

    private var dropImage: some View {
        Image(systemName: "drop.fill").font(.system(size: 50))
            .foregroundStyle(LinearGradient(colors: [SipColor.surfaceAqua, SipColor.action], startPoint: .top, endPoint: .bottom))
    }

    /// Gallery stills (S0101): the pack's poster frame, the drop above the water and the rings on it at once.
    @ViewBuilder private func poster(surface: CGFloat, width: CGFloat) -> some View {
        dropImage.position(x: width / 2, y: surface - 94)
        ForEach(0..<3, id: \.self) { i in
            Ellipse().stroke(.white.opacity([0.9, 0.5, 0.3][i]), lineWidth: [3, 1.5, 1][i])
                .frame(width: [90, 170, 255][i], height: [12, 22, 30][i])
                .position(x: width / 2, y: surface)
        }
    }

    @ViewBuilder private func drop(_ t: Double, surface: CGFloat, width: CGFloat) -> some View {
        let fall = min(1, max(0, (t - 0.15) / (Self.impactAt - 0.15)))
        if fall < 1 {
            dropImage
                .position(x: width / 2, y: surface * 0.55 + (surface * 0.45 - 18) * fall * fall)
                .opacity(fall > 0 ? 1 : 0)
        }
        ForEach(0..<3, id: \.self) { i in
            let r = min(1, max(0, (t - Self.impactAt - Double(i) * 0.12) / 0.7))
            if r > 0 && r < 1 {
                Ellipse().stroke(.white.opacity(0.8 * (1 - r)), lineWidth: 2)
                    .frame(width: 20 + r * (140 + CGFloat(i) * 50), height: 6 + r * (26 + CGFloat(i) * 8))
                    .position(x: width / 2, y: surface)
            }
        }
    }
}

// MARK: - 02 Welcome

/// S0102: the wordmark, the promise on the sky and a sample reef under it.
struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.m) {
            Text("sip")
                .sipText(SipTextStyle(size: 76, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
                .foregroundStyle(SipColor.action)
                .accessibilityAddTraits(.isHeader)
            // Narrowed so the line breaks after "glass", as S0102 draws it.
            Text("Every glass grows a reef.").sipText(.largeTitle).foregroundStyle(SipColor.ink)
                .frame(maxWidth: 260, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            // S0102 sets the promise with open leading.
            Text("Sip learns your day, nudges at the right moment, and turns each drink into something alive.")
                .sipText(.body)
                .lineSpacing(5)
                .foregroundStyle(SipColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Circle().fill(SipColor.action).frame(width: 8, height: 8).accessibilityHidden(true)
                Text("A Blue Tang joined your reef").sipText(.tag).foregroundStyle(SipColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .sipGlass(.light, in: .capsule)
            .frame(maxWidth: .infinity)
            // Mid-water, as S0102 places it; gives way first when text is large.
            Spacer(minLength: 0).frame(maxHeight: 120)
        }
        .padding(.horizontal, 28)
        .padding(.top, SipSpace.m)
        .safeAreaInset(edge: .bottom) {
            OnboardingFooter(title: "Get started", id: "02.getStarted",
                             note: "No account needed. Your data stays on your iPhone.", action: onStart)
        }
        .accessibilityIdentifier("screen.02")
    }
}

// MARK: - 03 Your goal

/// S0103: the goal on the sky, the inputs on a glass card over the water.
struct GoalSetupView: View {
    let onBack: () -> Void
    let onNext: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let profile = model.profile
        let goal = model.goalML
        VStack(spacing: 0) {
            OnboardingTopBar(onBack: onBack, index: 0)
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    OnboardingHeading(title: "Your daily goal",
                                      detail: "Sip works it out from you and your day. Change it any time.")
                        .padding(.horizontal, SipSpace.xs)
                    // The number stands on the water as on Today (S0103).
                    VStack(alignment: .leading, spacing: 0) {
                        Text("A day · about \(goal / profile.glassML) glasses").sipText(.body).foregroundStyle(SipColor.textSecondary)
                            .padding(.leading, SipSpace.s)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(goal.formatted()).sipText(.heroNumber).monospacedDigit()
                                .contentTransition(.numericText(value: Double(goal)))
                                .minimumScaleFactor(0.5).lineLimit(1)
                            Text("ml").sipText(.statValue)
                        }
                        .padding(.leading, SipSpace.xs)
                        .foregroundStyle(SipColor.ink)
                        .animation(SipMotion.tap, value: goal)
                    }
                    .padding(.top, 48)
                    .padding(.bottom, 6)
                    .accessibilityElement(children: .combine)
                    GoalInputsForm(onScene: true)
                        .padding(SipSpace.l)
                        .sipGlass(.light, in: .rect(cornerRadius: SipRadius.glassCard))
                        .environment(\.colorScheme, .light)
                }
                .padding(.horizontal, SipSpace.floatingMargin)
                .padding(.top, SipSpace.l)
                .padding(.bottom, SipSpace.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
            OnboardingFooter(title: "Start sipping", id: "03.start", note: "General guidance, not medical advice.", action: onNext)
        }
        .accessibilityIdentifier("screen.03")
    }
}

/// Weight, activity and climate inputs, shared by 03 and 52.
struct GoalInputsForm: View {
    /// S0103's glass card: weight on one row with its label, labels in body type.
    var onScene = false
    @Environment(AppModel.self) private var model

    var body: some View {
        let profile = model.profile
        VStack(alignment: .leading, spacing: onScene ? SipSpace.m : SipSpace.l) {
            if onScene {
                HStack(spacing: SipSpace.xs) {
                    label("Weight")
                    Spacer(minLength: SipSpace.s)
                    stepButton("minus", label: "Less weight") { $0.weightKg = max(30, $0.weightKg - 1) }
                    weight(profile)
                    stepButton("plus", label: "More weight") { $0.weightKg = min(200, $0.weightKg + 1) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityAdjustableAction(adjustWeight)
            } else {
                SectionHeader(title: "Weight")
                HStack {
                    stepButton("minus", label: "Less weight") { $0.weightKg = max(30, $0.weightKg - 1) }
                    Spacer()
                    weight(profile)
                    Spacer()
                    stepButton("plus", label: "More weight") { $0.weightKg = min(200, $0.weightKg + 1) }
                }
                .padding(SipSpace.s)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                .accessibilityElement(children: .contain)
                .accessibilityAdjustableAction(adjustWeight)
            }

            VStack(alignment: .leading, spacing: onScene ? SipSpace.s : SipSpace.l) {
                label("Activity")
                HStack(spacing: SipSpace.s) {
                    ForEach(Activity.allCases, id: \.self) { a in
                        SipChip(title: a.displayName, selected: profile.activity == a) {
                            withAnimation(SipMotion.tap) { model.updateProfile { $0.activity = a } }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: onScene ? SipSpace.s : SipSpace.l) {
                label("Where you live")
                HStack(spacing: SipSpace.s) {
                    ForEach(Climate.allCases, id: \.self) { c in
                        SipChip(title: c.displayName, selected: profile.climate == c) {
                            withAnimation(SipMotion.tap) { model.updateProfile { $0.climate = c } }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func label(_ title: String) -> some View {
        if onScene {
            Text(title).sipText(.body).foregroundStyle(SipColor.textSecondary).accessibilityAddTraits(.isHeader)
        } else {
            SectionHeader(title: title)
        }
    }

    @ViewBuilder private func weight(_ profile: Profile) -> some View {
        let text = Text("\(Int(profile.weightKg)) kg").monospacedDigit()
        Group {
            if onScene { text.sipText(.quickAdd) } else { text.font(SipFont.title) }
        }
        .foregroundStyle(SipColor.textPrimary)
        .contentTransition(.numericText(value: profile.weightKg))
    }

    private func adjustWeight(_ direction: AccessibilityAdjustmentDirection) {
        model.updateProfile {
            $0.weightKg = direction == .increment ? min(200, $0.weightKg + 1) : max(30, $0.weightKg - 1)
        }
    }

    private func stepButton(_ symbol: String, label: String, change: @escaping (inout Profile) -> Void) -> some View {
        Button {
            withAnimation(SipMotion.tap) { model.updateProfile(change) }
        } label: {
            // On the scene card the circle is 36 pt (S0103) inside the 44 pt target.
            Image(systemName: symbol).font(.headline)
                .frame(width: onScene ? 36 : 44, height: onScene ? 36 : 44)
                .background(onScene ? SipColor.ink.opacity(0.06) : SipColor.surface, in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}
