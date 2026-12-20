import SipCore
import SwiftUI

/// 01a, 02, 03, 13, 14, 15. The step is stored, so a relaunch resumes where the person left (G-02).
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model

    /// Raw values are stored; `sync` was added last so saved steps keep their meaning.
    private enum Step: Int { case splash, welcome, goal, permissions, plan, sync }

    var body: some View {
        let step = Step(rawValue: model.profile.onboardingStep) ?? .splash
        ZStack {
            switch step {
            case .splash: SplashIntroView { go(.welcome) }
            case .welcome: WelcomeView { go(.goal) }
            case .goal: GoalSetupView(onBack: { go(.welcome) }) { go(.permissions) }
            case .permissions: PermissionsPrimerView(onBack: { go(.goal) }) { go(.sync) }
            case .sync: SyncChoiceView { go(.plan) }
            case .plan: PlanSummaryView { model.finishOnboarding() }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.profile.onboardingStep)
    }

    private func go(_ step: Step) {
        model.updateProfile { $0.onboardingStep = step.rawValue }
    }
}

// MARK: - 01a Splash

struct SplashIntroView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropY: CGFloat = -300
    @State private var ripple = false
    @State private var showWordmark = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x3B9BFF), Color(hex: 0x0B57D0)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if !reduceMotion {
                ForEach(0..<3) { i in
                    Circle().stroke(.white.opacity(ripple ? 0 : 0.6), lineWidth: 2)
                        .frame(width: ripple ? 260 + CGFloat(i) * 60 : 10)
                        .animation(.easeOut(duration: 0.9).delay(0.45 + Double(i) * 0.12), value: ripple)
                }
                Image(systemName: "drop.fill").scaledFont(34).foregroundStyle(.white)
                    .offset(y: dropY).opacity(ripple ? 0 : 1)
            }
            VStack(spacing: SipSpace.s) {
                Text("sip").scaledFont(76, weight: .bold, design: .rounded)
                Text("Drink well. Feel it.").font(SipFont.headline).opacity(0.9)
            }
            .foregroundStyle(.white)
            .opacity(showWordmark ? 1 : 0)
            .scaleEffect(showWordmark || reduceMotion ? 1 : 0.9)
        }
        .contentShape(.rect)
        .onTapGesture(perform: onFinish)
        .accessibilityIdentifier("screen.01a")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to continue")
        .task {
            if reduceMotion {
                withAnimation(.easeIn(duration: 0.4)) { showWordmark = true }
            } else {
                withAnimation(.easeIn(duration: 0.45)) { dropY = 0 }
                ripple = true
                withAnimation(.spring(duration: 0.6).delay(0.7)) { showWordmark = true }
            }
            try? await Task.sleep(for: .seconds(1.6))
            onFinish()
        }
    }
}

// MARK: - 02 Welcome

struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        FitOrScroll {
        VStack(spacing: SipSpace.xl) {
            WelcomePreviewCard()
                // An illustration read as one element; its sample text stays at a size that fits the art.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .padding(.top, SipSpace.xl)
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("Hydration that runs on its own.")
                    .font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Sip learns your day, nudges at the right moment and turns every glass into something you can see grow.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            Button("Get started", action: onStart)
                .buttonStyle(.sipPrimary)
                .accessibilityIdentifier("02.getStarted")
        }
        .padding(.horizontal, SipSpace.margin)
        .padding(.bottom, SipSpace.l)
        }
        .background(SipColor.surface)
        .accessibilityIdentifier("screen.02")
    }
}

/// A live-rendered preview of Today with sample values, not an image.
private struct WelcomePreviewCard: View {
    private let sample = (counted: 1_450, goal: 2_500)

    var body: some View {
        ZStack(alignment: .topLeading) {
            VesselView(progress: Double(sample.counted) / Double(sample.goal))
            VStack(alignment: .leading, spacing: SipSpace.xs) {
                Text("Today").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                Text("\(sample.counted.formatted()) ml").font(SipFont.title).foregroundStyle(SipColor.textPrimary)
                Spacer()
                Label("A new fish joined your reef", systemImage: "fish.fill")
                    .font(SipFont.caption).foregroundStyle(SipColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SipSpace.m).padding(.vertical, SipSpace.s)
                    .background(SipColor.surface.opacity(0.92), in: .capsule)
            }
            .padding(SipSpace.l)
            // Sample numbers are art, not data: VoiceOver reads only the card's label.
            .accessibilityHidden(true)
        }
        .frame(height: 280)
        .background(SipColor.surfaceRaised)
        .clipShape(.rect(cornerRadius: SipRadius.bigCard))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the Today screen")
    }
}

// MARK: - 03 Your goal

struct GoalSetupView: View {
    let onBack: () -> Void
    let onNext: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let profile = model.profile
        let goal = model.goalML
        VStack(spacing: 0) {
            BackBar(action: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.xl) {
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        Text("Your daily goal").font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                        Text("Sip works it out from you and your day. You can change it any time.")
                            .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                    }
                    VStack(spacing: SipSpace.xs) {
                        BigNumber(value: goal).foregroundStyle(SipColor.textPrimary)
                            .animation(SipMotion.tap, value: goal)
                        Text("ml a day").font(SipFont.headline).foregroundStyle(SipColor.textSecondary)
                        Text("About \(goal / profile.glassML) glasses").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)

                    GoalInputsForm()
                    GuidanceNote()
                }
                .padding(.horizontal, SipSpace.margin)
                .padding(.bottom, SipSpace.xl)
            }
            Button("Start sipping", action: onNext)
                .buttonStyle(.sipPrimary)
                .padding(.horizontal, SipSpace.margin).padding(.bottom, SipSpace.l)
                .accessibilityIdentifier("03.start")
        }
        .background(SipColor.surface)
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

struct BackBar: View {
    let action: () -> Void
    var body: some View {
        HStack {
            Button(action: action) {
                Label("Back", systemImage: "chevron.left").font(.headline)
                    .frame(minHeight: 44)
            }
            Spacer()
        }
        .padding(.horizontal, SipSpace.margin)
    }
}
