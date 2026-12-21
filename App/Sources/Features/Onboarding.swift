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
                      lighting: .day, corals: step == .splash ? 0 : 4)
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

    /// Where the water stands: low under the splash wordmark, higher behind every later step.
    static let splashLevel = 0.58
    static let pageLevel = 0.68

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
        .padding(.top, 4)
    }
}

/// A step's title and line on the sky.
struct OnboardingHeading: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text(title).sipText(.largeTitle).foregroundStyle(SipColor.ink)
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
        .padding(.horizontal, SipSpace.floatingMargin)
        .padding(.bottom, SipSpace.m)
        .onboardingScrim()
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
                    if !reduceMotion && !still { drop(t, surface: surface, width: size.width) }
                    wordmark(t)
                        .position(x: size.width / 2, y: surface * 0.62)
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
            .sipText(SipTextStyle(size: 92, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
            .foregroundStyle(SipColor.action)
            .opacity(k)
            .scaleEffect(reduceMotion ? 1 : 1.06 - 0.06 * settle)
    }

    @ViewBuilder private func drop(_ t: Double, surface: CGFloat, width: CGFloat) -> some View {
        let fall = min(1, max(0, (t - 0.15) / (Self.impactAt - 0.15)))
        if fall < 1 {
            Image(systemName: "drop.fill").font(.system(size: 30)).foregroundStyle(SipColor.action)
                .position(x: width / 2, y: surface * 0.55 + (surface * 0.45 - 14) * fall * fall)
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
                .sipText(SipTextStyle(size: 52, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
                .foregroundStyle(SipColor.action)
                .accessibilityAddTraits(.isHeader)
            Text("Every glass grows a reef.").sipText(.largeTitle).foregroundStyle(SipColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Sip learns your day, nudges at the right moment, and turns each drink into something alive.")
                .sipText(.body).foregroundStyle(SipColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Circle().fill(SipColor.action).frame(width: 6, height: 6).accessibilityHidden(true)
                Text("A Blue Tang joined your reef").sipText(.caption).foregroundStyle(SipColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .sipGlass(.lightSolid, in: .capsule)
            .frame(maxWidth: .infinity)
            .padding(.bottom, SipSpace.xl)
        }
        .padding(.horizontal, SipSpace.floatingMargin)
        .padding(.top, SipSpace.l)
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
                    VStack(alignment: .leading, spacing: 0) {
                        Text("A day · about \(goal / profile.glassML) glasses").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(goal.formatted()).sipText(.heroNumber).monospacedDigit()
                                .contentTransition(.numericText(value: Double(goal)))
                                .minimumScaleFactor(0.5).lineLimit(1)
                            Text("ml").sipText(.heroUnit)
                        }
                        .foregroundStyle(SipColor.ink)
                        .animation(SipMotion.tap, value: goal)
                    }
                    .accessibilityElement(children: .combine)
                    GoalInputsForm()
                        .padding(SipSpace.l)
                        .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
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
    @Environment(AppModel.self) private var model

    var body: some View {
        let profile = model.profile
        VStack(alignment: .leading, spacing: SipSpace.l) {
            SectionHeader(title: "Weight")
            HStack {
                stepButton("minus", label: "Less weight") { $0.weightKg = max(30, $0.weightKg - 1) }
                Spacer()
                Text("\(Int(profile.weightKg)) kg").font(SipFont.title).monospacedDigit()
                    .foregroundStyle(SipColor.textPrimary)
                    .contentTransition(.numericText(value: profile.weightKg))
                Spacer()
                stepButton("plus", label: "More weight") { $0.weightKg = min(200, $0.weightKg + 1) }
            }
            .padding(SipSpace.s)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
            .accessibilityElement(children: .contain)
            .accessibilityAdjustableAction { direction in
                model.updateProfile {
                    $0.weightKg = direction == .increment ? min(200, $0.weightKg + 1) : max(30, $0.weightKg - 1)
                }
            }

            SectionHeader(title: "Activity")
            HStack(spacing: SipSpace.s) {
                ForEach(Activity.allCases, id: \.self) { a in
                    SipChip(title: a.displayName, selected: profile.activity == a) {
                        withAnimation(SipMotion.tap) { model.updateProfile { $0.activity = a } }
                    }
                }
            }
            SectionHeader(title: "Where you live")
            HStack(spacing: SipSpace.s) {
                ForEach(Climate.allCases, id: \.self) { c in
                    SipChip(title: c.displayName, selected: profile.climate == c) {
                        withAnimation(SipMotion.tap) { model.updateProfile { $0.climate = c } }
                    }
                }
            }
        }
    }

    private func stepButton(_ symbol: String, label: String, change: @escaping (inout Profile) -> Void) -> some View {
        Button {
            withAnimation(SipMotion.tap) { model.updateProfile(change) }
        } label: {
            Image(systemName: symbol).font(.headline).frame(width: 44, height: 44)
                .background(SipColor.surface, in: .circle)
        }
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}
