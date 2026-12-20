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
            BackBar(action: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.xl) {
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        Text("Make your goal smarter.").font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                        Text("Turn on what helps. You can change these any time in You.")
                            .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                    }
                    VStack(spacing: SipSpace.m) {
                        permissionRow(symbol: "bell.badge.fill", tint: SipColor.link, title: "Smart reminders",
                                      detail: "A nudge only when it helps, never during your quiet hours.") {
                            notificationControl
                        }
                        permissionRow(symbol: "heart.fill", tint: SipColor.danger, title: "Apple Health",
                                      detail: "Workouts adjust how much you need today.") {
                            if model.profile.healthWrite { onLabel } else {
                                allowButton { model.moment = .connectHealth }
                            }
                        }
                        permissionRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Local weather",
                                      detail: "Hot days raise your goal a little.") {
                            if model.profile.weatherOn, model.weather.status != .denied { onLabel } else if model.weather.status == .denied {
                                Text("Off in Settings").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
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
                    Label("Your data stays on your iPhone. Sip never sells it.", systemImage: "lock.fill")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                .padding(.horizontal, SipSpace.margin)
            }
            Button("Continue", action: onNext)
                .buttonStyle(.sipPrimary)
                .padding(.horizontal, SipSpace.margin).padding(.bottom, SipSpace.l)
                .accessibilityIdentifier("13.continue")
        }
        .background(SipColor.surface)
        .accessibilityIdentifier("screen.13")
        .task { notificationStatus = await model.nudges.status() }
    }

    private var onLabel: some View {
        Label("On", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(SipColor.success)
    }

    private func allowButton(_ action: @escaping () -> Void) -> some View {
        Button("Allow", action: action).font(.subheadline.weight(.semibold)).buttonStyle(.borderedProminent).tint(SipColor.action)
    }

    @ViewBuilder private var notificationControl: some View {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            Label("On", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold))
                .foregroundStyle(SipColor.success)
        case .denied:
            Button("Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.subheadline.weight(.semibold))
        default:
            Button("Allow") {
                Task {
                    let granted = await model.nudges.requestPermission()
                    model.updateProfile { $0.reminders.enabled = granted }
                    notificationStatus = await model.nudges.status()
                    model.replanNudges()
                }
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderedProminent).tint(SipColor.action)
            .accessibilityIdentifier("13.allowReminders")
        }
    }

    private func permissionRow<Control: View>(symbol: String, tint: Color, title: String, detail: String,
                                              @ViewBuilder control: () -> Control) -> some View {
        // At accessibility text sizes the control moves under the text so words never break mid-word.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.m))
            : AnyLayout(HStackLayout(alignment: .top, spacing: SipSpace.m))
        return SipCard {
            layout {
                HStack(alignment: .top, spacing: SipSpace.m) {
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: symbol).foregroundStyle(tint).font(.title3)
                            .frame(width: 40, height: 40).background(tint.opacity(0.15), in: .rect(cornerRadius: 12))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: SipSpace.xs) {
                        Text(title).font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                        Text(detail).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SipSpace.s)
                control().frame(minHeight: 44)
            }
        }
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
        let r = model.profile.reminders
        let items: [(String, String, String)] = [
            ("drop.fill", "\(goal.formatted()) ml a day", "\(goal / model.profile.glassML) glasses · from weight, activity and climate"),
            ("bell.fill", "Reminders that fit your day", "Wake \(clock(r.wakeMinutes)), sleep \(clock(r.bedtimeMinutes))"),
            ("fish.fill", "Your reef is ready", "First fish hatches at \(SipConfig.firstFishPercent.value)%"),
        ]
        FitOrScroll {
        VStack(alignment: .leading, spacing: SipSpace.xl) {
            Text("BUILDING YOUR PLAN").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                .padding(.top, SipSpace.xxl)
            VStack(spacing: SipSpace.m) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    SipCard {
                        HStack(spacing: SipSpace.m) {
                            Image(systemName: shown > i ? "checkmark.circle.fill" : item.0)
                                .font(.title2).foregroundStyle(shown > i ? SipColor.success : SipColor.accentWater)
                                .contentTransition(.symbolEffect(.replace))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.1).font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                                Text(item.2).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .opacity(shown >= i ? 1 : 0)
                    .offset(y: shown >= i || reduceMotion ? 0 : 12)
                }
            }
            GuidanceNote()
            Spacer()
            Button("Log your first glass", action: onDone)
                .buttonStyle(.sipPrimary)
                .accessibilityIdentifier("15.done")
        }
        .padding(.horizontal, SipSpace.margin)
        .padding(.bottom, SipSpace.l)
        }
        .background(SipColor.surface)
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
