import SipCore
import SwiftUI

/// Presents every `Moment` from one place so screens never stack two sheets.
struct MomentRouter: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        @Bindable var model = model
        content
            .sheet(item: Binding(get: { model.moment.flatMap { $0.isCover ? nil : $0 } }, set: { model.moment = $0 })) { moment in
                sheet(moment)
            }
            .fullScreenCover(item: Binding(get: { model.moment.flatMap { $0.isCover ? $0 : nil } }, set: { model.moment = $0 })) { moment in
                cover(moment)
            }
    }

    @ViewBuilder private func sheet(_ moment: Moment) -> some View {
        switch moment {
        case .log: LogDrinkSheet()
        case .askSip: AskSipView()
        case .forecast: ThirstForecastView()
        case .paywall: PlusPaywallView()
        case .safety: TooMuchWaterView()
        case .streakRisk: StreakRiskView()
        case .splash: SplashReceivedView().presentationDetents([.medium, .large])
        case .recap: NavigationStack { WeeklyRecapView(closes: true).sipRoutes() }
        case .energy: NavigationStack { EnergyCheckInView().sipRoutes() }
        case .connectHealth: ConnectHealthView()
        default: EmptyView()
        }
    }

    @ViewBuilder private func cover(_ moment: Moment) -> some View {
        switch moment {
        case .pour: TiltPourView()
        case .scan: BottleScanView()
        case .camera: DrinkCameraView()
        case .run: RunModeView()
        case .plusWelcome: PlusWelcomeView()
        default: EmptyView()
        }
    }
}

extension Moment {
    var isCover: Bool { [.pour, .scan, .camera, .run, .plusWelcome].contains(self) }
}

// MARK: - 24 Streak at risk

struct StreakRiskView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let needed = StreakEngine.neededForStreak(countedML: model.countedToday, goalML: model.goalML)
        let minutesLeft = max(0, model.profile.reminders.quietFromMinutes - model.minuteOfDay)
        let glasses = Int((Double(needed) / 250).rounded(.up))
        VStack(spacing: SipSpace.l) {
            Text(model.now.formatted(date: .omitted, time: .shortened)).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            FlameBadge(days: model.streakYesterday).scaleEffect(1.6).padding(.vertical, SipSpace.l)
            Text("DAY STREAK").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
            Text(needed == 0 ? "Your streak is safe" : "\(glasses == 1 ? "One glass" : "\(glasses) glasses") to keep it alive")
                .font(SipFont.largeTitle).multilineTextAlignment(.center)
            if needed > 0 {
                Text("You are at \(model.percentToday)% with \(minutesLeft / 60) hours \(minutesLeft % 60) minutes left. \(model.fmt(needed)) gets you over \(SipConfig.streakThresholdPercent.value)%.")
                    .font(SipFont.body).multilineTextAlignment(.center).foregroundStyle(SipColor.textSecondary)
            }
            Spacer()
            if needed > 0 {
                Button("Log \(model.fmt(GoalEngine.round50(max(needed, 250)))) now") {
                    model.log(.water, volumeML: GoalEngine.round50(max(needed, 250)))
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
                if model.freezes.freezesLeft > 0 {
                    Button("Use a streak freeze · \(model.freezes.freezesLeft) left") { model.useFreezeToday(); dismiss() }
                        .buttonStyle(.sipSecondary)
                }
            } else {
                Button("Done") { dismiss() }.buttonStyle(.sipPrimary)
            }
        }
        .padding(SipSpace.xl)
        .accessibilityIdentifier("screen.24")
    }
}

// MARK: - 69 Too much water

struct TooMuchWaterView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let recent = SafetyLimiter.lastWindowML(model.todayEntries, now: model.now)
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("That is a lot of water").font(SipFont.largeTitle)
                Text("You logged \(model.fmtLong(recent)) in the last 3 hours.").font(SipFont.headline)
                Text("Drinking a lot very fast can lower the salt in your blood. Spreading it out through the day is safer.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                SectionHeader(title: "What Sip does now")
                VStack(spacing: 0) {
                    row("Nudges", "Paused today")
                    row("Goal ring", "Shows full")
                    row("Streak", "Counted")
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                Text("If you feel sick, confused or get a bad headache after drinking a lot, get medical help.")
                    .font(SipFont.body.weight(.semibold))
                Text("Sample threshold. Final limits need review by a doctor or dietitian.")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                Button("I understand") {
                    model.updateProfile { $0.safetyShownDayKey = model.todayKey }
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
            }
            .padding(SipSpace.xl)
        }
        .interactiveDismissDisabled()
        .accessibilityIdentifier("screen.69")
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title).font(SipFont.row); Spacer(); Text(value).font(SipFont.row.weight(.semibold)) }
            .padding(.vertical, SipSpace.m)
    }
}

// MARK: - 50 Run mode

/// Phone-side run mode: elapsed time and an estimated sweat loss from weather. Distance and pace come
/// from the Watch workout when one is running; without it they are not shown.
struct RunModeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date()
    @State private var ended: Int?

    var body: some View {
        let temp = model.weather.snapshot?.maxTempC ?? 22
        let humid = model.weather.snapshot?.humid ?? false
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let seconds = ctx.date.timeIntervalSince(start)
                let loss = ended ?? RunEstimator.lossML(tempC: temp, humid: humid, seconds: seconds)
                ScrollView {
                    VStack(alignment: .leading, spacing: SipSpace.l) {
                        Text(ended == nil ? "RUN MODE · LIVE" : "RUN MODE · DONE").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                        Text("Your run").font(SipFont.largeTitle)
                        Text("Started \(start.formatted(date: .omitted, time: .shortened))").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(loss)").scaledFont(72, weight: .bold, design: .rounded).monospacedDigit()
                            VStack(alignment: .leading) {
                                Text("ml lost to sweat").font(SipFont.headline)
                                Text("estimate").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            }
                        }
                        HStack(spacing: SipSpace.m) {
                            StatTile(title: "time", value: Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))
                            StatTile(title: humid ? "humid" : "dry", value: "\(Int(temp.rounded()))°")
                        }
                        if ended == nil {
                            SipCard {
                                VStack(alignment: .leading) {
                                    Text("Sip 150 ml every 5 km").font(SipFont.headline)
                                    Text("With Sip on Apple Watch, your wrist taps at each mark. Raise it and press +150.").font(SipFont.footnote)
                                }
                            }
                            Button("+150 ml") { model.log(.water, volumeML: 150, source: .manual, note: "During run") }.buttonStyle(.sipSecondary)
                            Button("End run") { ended = loss; Task { await SipActivityController.endAll() } }.buttonStyle(.sipPrimary)
                        } else {
                            let recovery = RunEstimator.recoveryML(lossML: loss)
                            SectionHeader(title: "After the run")
                            Text("Drink \(model.fmt(recovery)) in the next hour").font(SipFont.title)
                            Text("Sip adds it to today and moves your nudges.").font(SipFont.footnote)
                            Button("Log \(model.fmt(recovery)) now") { model.log(.water, volumeML: recovery, note: "Run recovery"); dismiss() }
                                .buttonStyle(.sipPrimary)
                            Button("Later") { dismiss() }.frame(maxWidth: .infinity)
                        }
                        Text("Sweat loss is an estimate from time and weather. Not medical advice.")
                            .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    .padding(SipSpace.xl)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .task {
            start = .now
            model.updateProfile { $0.runAt = start }
            await SipActivityController.start(LedgerService.snapshot(in: model.context, now: model.now, timeZone: model.timeZone), runAt: start)
        }
        .accessibilityIdentifier("screen.50")
    }
}
