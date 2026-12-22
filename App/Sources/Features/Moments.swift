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
        case .paywall: PlusPaywallView()
        case .safety: TooMuchWaterView()
        case .streakRisk: StreakRiskView()
        case .splash: SplashReceivedView()
        case .energy: EnergyCheckInView()
        // S0105: a part-height sheet over Today, opaque so its grey lines keep their contrast.
        case .connectHealth: ConnectHealthView().presentationDetents([.medium, .large]).presentationBackground(SipColor.surface)
        case .watchDiffers: LedgerConflictSheet()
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
        // S0405 and S0408 are drawn full screen with a close button: the recap story and the forecast page.
        case .recap: NavigationStack { WeeklyRecapView(closes: true).sipRoutes() }
        case .forecast: ThirstForecastView()
        default: EmptyView()
        }
    }
}

extension Moment {
    var isCover: Bool { [.pour, .scan, .camera, .run, .plusWelcome, .recap, .forecast].contains(self) }
}

/// D-55: a part-height sheet as tall as its content, so the screen beneath shows above it as drawn (S0302, S0901 to
/// S0903). It still opens to full height, and the content scrolls, when larger text does not fit; at accessibility
/// sizes it is always full height.
struct FittedSheet<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 360
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(height + SipSpace.l), .large])
    }
}

// MARK: - 24 Streak at risk

struct StreakRiskView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let needed = StreakEngine.neededForStreak(countedML: model.countedToday, goalML: model.goalML)
        let minutesLeft = max(0, model.profile.reminders.quietFromMinutes - model.minuteOfDay)
        let glasses = Int((Double(needed) / 250).rounded(.up))
        let time = model.now.formatted(date: .omitted, time: .shortened)
        // S0901: a calm sheet over Today: the streak, what it takes and the time left, then two buttons.
        FittedSheet {
            VStack(spacing: SipSpace.s) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(SipColor.warmth)
                    Text(model.streakYesterday.formatted()).sipText(.rowTitle).monospacedDigit().foregroundStyle(SipColor.textPrimary)
                }
                .padding(.horizontal, SipSpace.m)
                .frame(minHeight: 36)
                .background(SipColor.warmth.opacity(0.18), in: .capsule)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(model.streakYesterday) day streak, at \(time)")
                Text("DAY STREAK · \(time)").sipText(.goalLabel).foregroundStyle(SipColor.textSecondary)
                    .accessibilityHidden(true)
                Text(needed == 0 ? "Your streak is safe" : "\(glasses == 1 ? "One glass" : "\(glasses) glasses") to keep it alive")
                    .sipText(.statValue).foregroundStyle(SipColor.textPrimary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if needed > 0 {
                    Text("You are at \(model.percentToday) percent with \(Self.timeLeft(minutesLeft)) left. \(model.fmt(needed)) gets you to \(SipConfig.streakThresholdPercent.value) percent.")
                        .sipText(.body).multilineTextAlignment(.center).foregroundStyle(SipColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, SipSpace.xs)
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
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.l)
        }
        .presentationDragIndicator(.visible)
        // Solid, so text never sits on the scene (U-08).
        .presentationBackground(SipColor.surface)
        .accessibilityIdentifier("screen.24")
    }

    /// "1 hour 50 minutes", "3 hours", "40 minutes".
    static func timeLeft(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        let hours = h == 0 ? nil : "\(h) \(h == 1 ? "hour" : "hours")"
        let mins = m == 0 && h > 0 ? nil : "\(m) \(m == 1 ? "minute" : "minutes")"
        return [hours, mins].compactMap { $0 }.joined(separator: " ")
    }
}

// MARK: - 69 Too much water

struct TooMuchWaterView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let recent = SafetyLimiter.lastWindowML(model.todayEntries, now: model.now)
        FittedSheet {
            // S0902: plain and still. No animation, no celebration, no sound (8.6).
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Image(systemName: "exclamationmark.triangle.fill").font(.title2).foregroundStyle(SipColor.warmth)
                    .frame(width: 52, height: 52)
                    .background(SipColor.warmth.opacity(0.15), in: .rect(cornerRadius: 14))
                    .accessibilityHidden(true)
                Text("That is a lot of water").sipText(.statValue).foregroundStyle(SipColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("You logged \(model.fmtLong(recent)) in the last 3 hours. Drinking a lot very fast can lower the salt in your blood. Spreading it out through the day is safer.")
                    .sipText(.body).foregroundStyle(SipColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) {
                    row("Nudges", "Paused today")
                    row("Goal", "Shows full")
                    row("Streak", "Counted")
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                .accessibilityElement(children: .contain)
                .accessibilityLabel("What Sip does now")
                Text("If you feel sick, confused or get a bad headache after drinking a lot, get medical help.")
                    .sipText(.tag).foregroundStyle(SipColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                // Kept: the threshold is a sample value that needs a doctor's review (screens.json S0902).
                Text("Sample threshold. Final limits need review by a doctor or dietitian.")
                    .sipText(.caption).foregroundStyle(SipColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("I understand") {
                    model.updateProfile { $0.safetyShownDayKey = model.todayKey }
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.l)
        }
        .interactiveDismissDisabled()
        .presentationDragIndicator(.visible)
        .presentationBackground(SipColor.surface)
        .accessibilityIdentifier("screen.69")
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).sipText(.body).foregroundStyle(SipColor.textSecondary)
            Spacer()
            Text(value).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
        }
        .frame(minHeight: 42)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 50 Run mode

/// S0307: underwater gradient with still light shafts and no creatures, for legibility while moving.
private struct RunBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1E6FD8), Color(hex: 0x0B3F9E), Color(hex: 0x072A6E)], startPoint: .top, endPoint: .bottom)
            GeometryReader { g in
                ForEach(0..<5, id: \.self) { i in
                    LinearGradient(colors: [.white.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(width: g.size.width * 0.12, height: g.size.height * 0.75)
                        .rotationEffect(.degrees(14), anchor: .top)
                        .position(x: g.size.width * (0.1 + 0.2 * Double(i)), y: g.size.height * 0.36)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Phone-side run mode: elapsed time and an estimated sweat loss from weather. Distance and pace are not
/// shown, because nothing measures them yet.
struct RunModeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date()
    @State private var ended: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var note: some View {
        Text("Sweat loss is an estimate from time and weather. Not medical advice.")
            .sipText(.micro).foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        let stats = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))
        let temp = model.todayWeather?.maxTempC ?? 22
        let humid = model.todayWeather?.humid ?? false
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let seconds = ctx.date.timeIntervalSince(start)
            let loss = ended ?? RunEstimator.lossML(tempC: temp, humid: humid, seconds: seconds)
            // Stacked, not inset: large text must stop above the buttons, not scroll on behind them.
            VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.m) {
                    Text(ended == nil ? "RUN MODE · LIVE" : "RUN MODE · DONE").sipText(.goalLabel)
                    Text("Your run").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
                    HStack(alignment: .center, spacing: SipSpace.s) {
                        Text(Units.number(loss, model.unit)).sipText(.heroNumber).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(Units.suffix(model.unit)) lost to sweat").sipText(.rowTitle)
                            Text("estimate").sipText(.caption)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    stats {
                        GlassStat(title: "Time", value: Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))
                        GlassStat(title: "Feels like", value: "\(Int(temp.rounded()))° \(humid ? "humid" : "dry")")
                    }
                    if ended == nil {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sip \(model.fmt(150)) every 5 km").sipText(.rowTitle)
                            Text("Press +\(model.fmt(150)) below each time, so it counts toward today.").sipText(.footnote)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(GlassCapsuleButtonStyle.tint, in: .rect(cornerRadius: SipRadius.glassCard))
                        .sipGlass(.dark, in: .rect(cornerRadius: SipRadius.glassCard))
                        .accessibilityElement(children: .combine)
                        // Kept from the built screen, below the drawn cards so the hero and cards sit where S0307 draws them.
                        Text("Started \(start.formatted(date: .omitted, time: .shortened))").sipText(.footnote)
                            .foregroundStyle(.white.opacity(0.85))
                    } else {
                        let recovery = RunEstimator.recoveryML(lossML: loss)
                        Text("After the run").sipText(.rowTitle).accessibilityAddTraits(.isHeader)
                        Text("Drink \(model.fmt(recovery)) in the next hour").sipText(.sheetTitle)
                        Text("Sip adds it to today and moves your nudges.").sipText(.footnote)
                    }
                    // Pinned under the buttons it would cover the cards at accessibility sizes.
                    if typeSize.isAccessibilitySize { note }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SipSpace.floatingMargin)
                .padding(.top, SipSpace.s)
            }
                VStack(spacing: SipSpace.s) {
                    if ended == nil {
                        Button("+\(model.fmt(150))") { model.log(.water, volumeML: 150, source: .manual, note: "During run") }.buttonStyle(.sipOnScene)
                        Button("End run") { ended = loss; Task { await SipActivityController.endAll() } }.buttonStyle(.sipGlassDark)
                    } else {
                        let recovery = RunEstimator.recoveryML(lossML: loss)
                        Button("Log \(model.fmt(recovery)) now") { model.log(.water, volumeML: recovery, note: "Run recovery"); dismiss() }
                            .buttonStyle(.sipOnScene)
                        Button("Later") { dismiss() }.buttonStyle(.sipGlassDark)
                    }
                    if !typeSize.isAccessibilitySize { note.multilineTextAlignment(.center) }
                }
                .padding(.horizontal, SipSpace.floatingMargin).padding(.bottom, SipSpace.s)
            }
        }
        .background { RunBackdrop() }
        .safeAreaInset(edge: .top, alignment: .leading) {
            RoundGlassButton(symbol: "xmark", label: "Close") { dismiss() }
                .padding(.horizontal, SipSpace.floatingMargin)
        }
        .environment(\.colorScheme, .dark)
        .task {
            // Gallery S0307 holds the drawn run, 24:10 in; a real run starts now.
            start = .now.addingTimeInterval(-Gallery.runElapsed)
            model.updateProfile { $0.runAt = start }
            await SipActivityController.start(LedgerService.snapshot(in: model.context, now: model.now, timeZone: model.timeZone), runAt: start)
        }
        .accessibilityIdentifier("screen.50")
    }
}
