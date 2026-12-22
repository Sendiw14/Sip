import SipCore
import SwiftUI
import UserNotifications

// MARK: - 13 Permissions

/// Each row raises its own system prompt. Continue is always enabled; denial never blocks.
struct PermissionsPrimerView: View {
    let onBack: () -> Void
    let onNext: () -> Void
    @Environment(AppModel.self) private var model
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            OnboardingTopBar(onBack: onBack, index: 1)
            // S0104: the heading on the sky, the three cards in the water just above Continue.
            OnboardingBottomScroll {
                OnboardingHeading(title: "Make your goal\nsmarter.",
                                  detail: "Turn on what helps. You can change these any time in You.")
                    .padding(.horizontal, SipSpace.margin)
                    .padding(.top, SipSpace.l)
                Spacer(minLength: SipSpace.xxl)
                VStack(spacing: SipSpace.m) {
                    permissionRow(symbol: "bell.fill", tint: SipColor.link, title: "Smart reminders",
                                  detail: "A nudge only when it helps, never in quiet hours") {
                        notificationControl
                    }
                    permissionRow(symbol: "heart.fill", tint: SipColor.danger, title: "Apple Health",
                                  detail: "Workouts adjust how much you need today") {
                        if model.profile.healthWrite { onLabel } else {
                            allowButton { model.moment = .connectHealth }
                        }
                    }
                    permissionRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Local weather",
                                  detail: "Hot days raise your goal a little") {
                        if model.profile.weatherOn, model.weather.status != .denied { onLabel } else if model.weather.status == .denied {
                            Text("Off in Settings").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                        } else {
                            allowButton {
                                Task {
                                    await model.weather.requestPermission()
                                    model.updateProfile { $0.weatherOn = true }
                                    await model.weather.refresh(enabled: true)
                                }
                            }
                        }
                    }
                }
                .environment(\.colorScheme, .light)
                .padding(.bottom, 26)
                .padding(.horizontal, SipSpace.floatingMargin)
            }
            OnboardingFooter(title: "Continue", id: "13.continue",
                             note: "Your data stays on your iPhone. Sip never sells it.", action: onNext)
        }
        .accessibilityIdentifier("screen.13")
        .task { notificationStatus = await model.nudges.status() }
    }

    private var onLabel: some View {
        Label("On", systemImage: "checkmark").sipText(.chip).foregroundStyle(SipColor.mintText)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(SipColor.success.opacity(0.14), in: .capsule)
    }

    private func allowButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("Allow").sipText(.chip).foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(SipColor.action, in: .capsule)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var notificationControl: some View {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            onLabel
        case .denied:
            Button("Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.subheadline.weight(.semibold))
        default:
            allowButton {
                Task {
                    let granted = await model.nudges.requestPermission()
                    model.updateProfile { $0.reminders.enabled = granted }
                    notificationStatus = await model.nudges.status()
                    model.replanNudges()
                }
            }
            .accessibilityIdentifier("13.allowReminders")
        }
    }

    private func permissionRow<Control: View>(symbol: String, tint: Color, title: String, detail: String,
                                              @ViewBuilder control: () -> Control) -> some View {
        // At accessibility text sizes the control moves under the text so words never break mid-word.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.m))
            : AnyLayout(HStackLayout(alignment: .top, spacing: SipSpace.m))
        return layout {
            HStack(alignment: .center, spacing: SipSpace.m) {
                if !typeSize.isAccessibilitySize {
                    IconTile(symbol: symbol, accent: tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                    Text(detail).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: SipSpace.s)
            control().frame(minHeight: 44)
        }
        .padding(.horizontal, 14).padding(.vertical, 13)
        .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
    }
}

// MARK: - 15 Your plan

struct PlanSummaryView: View {
    let onDone: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        let goal = model.goalML
        let firstFishML = goal * SipConfig.firstFishPercent.value / 100
        let r = model.profile.reminders
        let items: [(String, String, String)] = [
            ("drop.fill", "\(goal.formatted()) ml a day", "\(goal / model.profile.glassML) glasses, from weight, activity and climate"),
            ("bell.fill", "Reminders that fit your day", "Wake \(clock(r.wakeMinutes)), sleep \(clock(r.bedtimeMinutes))"),
            ("fish.fill", "Your reef is waiting", "First fish hatches at \(SipConfig.firstFishPercent.value) percent"),
        ]
        VStack(spacing: 0) {
            OnboardingTopBar(index: 3)
            // S0107: the plan on the sky, the egg waiting in the water just above the button.
            OnboardingBottomScroll {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Text("Your plan is ready").sipText(.pageTitle).foregroundStyle(SipColor.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, SipSpace.xs)
                    VStack(spacing: SipSpace.s) {
                        ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                            HStack(spacing: SipSpace.m) {
                                Image(systemName: shown > i ? "checkmark.circle.fill" : item.0)
                                    .font(.title2).foregroundStyle(shown > i ? SipColor.success : SipColor.accentWater)
                                    .contentTransition(.symbolEffect(.replace))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.1).sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                                    Text(item.2).sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 13.5)
                            .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
                            .accessibilityElement(children: .combine)
                            .opacity(shown >= i ? 1 : 0)
                            .offset(y: shown >= i || reduceMotion ? 0 : 12)
                        }
                    }
                    .environment(\.colorScheme, .light)
                }
                .padding(.horizontal, SipSpace.floatingMargin)
                .padding(.top, 10)
                Spacer(minLength: SipSpace.xxl)
                VStack(spacing: 33) {
                    Egg(width: 44)
                    Text("Your first fish hatches at \(firstFishML.formatted()) ml").sipText(.caption).foregroundStyle(SipColor.ink)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .sipGlass(.lightSolid, in: .capsule)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 71)
            }
            OnboardingFooter(title: "Log my first glass", id: "15.done", note: "General guidance, not medical advice.", action: onDone)
        }
        .accessibilityIdentifier("screen.15")
        .task {
            for i in 1...items.count {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 450))
                withAnimation(SipMotion.tap) { shown = i }
            }
        }
    }
}

/// "7 AM", "4:30 PM" from minutes after midnight.
func clock(_ minutes: Int) -> String {
    let h = (minutes / 60) % 24, m = minutes % 60
    let hour12 = h % 12 == 0 ? 12 : h % 12
    let suffix = h < 12 ? "AM" : "PM"
    return m == 0 ? "\(hour12) \(suffix)" : "\(hour12):\(m < 10 ? "0" : "")\(m) \(suffix)"
}
