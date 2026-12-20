import SipCore
import SwiftUI

/// 04, 04b, 56, 16, 17, 57, 58, 59, 24 and 75: one view, rendered from state.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: DrinkEntry?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.xl) {
                    header
                    if model.isOffline { OfflineBanner() }
                    if model.showLightDayCard { LightDayCard() }
                    if model.streakAtRisk { StreakRiskBanner() }
                    if model.safetyTripped { SafetyBanner() }
                    switch model.phase {
                    case .morning: MorningCard()
                    case .night, .goalDone: NightCard()
                    case .day: HeroCard()
                    }
                    if model.isHotDay, model.phase == .day { HeatDayCard() }
                    if model.phase == .day || model.phase == .morning { QuickAddRow() }
                    if let next = model.nextNudge, model.phase == .day { NextSipCard(nudge: next) }
                    if model.nudgesPaused, model.phase == .day, !model.safetyTripped { PausedCard() }
                    if Set(model.todayEntries.map(\.kind.mixGroup)).count > 1 { TodayMixCard() }
                    sipsList
                }
                .padding(.horizontal, SipSpace.margin)
                .padding(.bottom, 120)
            }
            .background(SkyBackground().ignoresSafeArea())
            .navigationTitle("Today")
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.moment = .askSip } label: { Image(systemName: "sparkles") }
                        .accessibilityLabel("Ask Sip")
                }
                ToolbarItem(placement: .topBarTrailing) { FlameBadge(days: model.streak) }
            }
            .sipRoutes()
            .sheet(item: $editing) { EditEntrySheet(entry: $0) }
        }
        .accessibilityIdentifier(model.phase == .morning ? "screen.16" : model.phase == .day ? "screen.04" : "screen.17")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(model.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
        }
    }

    @ViewBuilder private var sipsList: some View {
        let entries = model.todayEntries.reversed()
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                HStack {
                    SectionHeader(title: "Today's sips")
                    NavigationLink("See your day", value: Route.day(model.todayKey)).font(.subheadline.weight(.semibold))
                }
                VStack(spacing: 0) {
                    ForEach(Array(entries)) { entry in
                        Button { editing = entry } label: { EntryRow(entry: entry) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { editing = entry }
                                Button("Delete", systemImage: "trash", role: .destructive) { model.delete(entry.id) }
                            }
                        if entry.id != entries.last?.id { Divider().padding(.leading, 48) }
                    }
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
            }
        } else if model.phase == .day {
            // 42: never a blank list.
            EmptyStateView(symbol: "drop", title: "Your first sip awaits", message: "Log a glass, or scan a bottle instead.",
                           actionTitle: "Log a glass") { model.log(.water, volumeML: 250) }
            Button("Scan a bottle instead") { model.moment = .scan }.buttonStyle(.sipSecondary)
        }
    }
}

struct EntryRow: View {
    @Environment(AppModel.self) private var model
    let entry: DrinkEntry
    var showDate = false

    var body: some View {
        SipRow(symbol: entry.kind.symbolName, title: entry.kind.displayName, subtitle: subtitle) {
            Text(model.fmt(entry.volumeML)).font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(SipColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.kind.displayName), \(entry.volumeML) millilitres, \(entry.loggedAt.formatted(date: .omitted, time: .shortened)), counts as \(entry.countedML)")
        .accessibilityHint("Double tap to edit")
    }

    private var subtitle: String {
        let time = showDate ? entry.loggedAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
                            : entry.loggedAt.formatted(date: .omitted, time: .shortened)
        var parts = [time]
        if entry.factorPercent < 100 { parts.append("Counts at \(entry.factorPercent)%") }
        if entry.source == .scan { parts.append("Bottle scan") }
        if let note = entry.note, !note.isEmpty { parts.append(note) }
        return parts.joined(separator: " · ")
    }
}

/// Hero vessel with the count, the goal line and the pace pill. Tapping the water logs a glass (58).
private struct HeroCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var ripples: [Ripple] = []

    struct Ripple: Identifiable { let id = UUID(); let point: CGPoint }

    var body: some View {
        let counted = model.countedToday, goal = model.goalML
        // Accessibility text sizes stack the header and pills so nothing truncates.
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s))
            : AnyLayout(HStackLayout(spacing: SipSpace.s))
        ZStack(alignment: .topLeading) {
            VesselView(progress: model.progressToday)
            ForEach(ripples) { RippleView(point: $0.point) }
            VStack(alignment: .leading, spacing: SipSpace.xs) {
                row {
                    Text("Hydration").font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
                    if !typeSize.isAccessibilitySize { Spacer() }
                    Text("\(model.percentToday)%").font(SipFont.title).foregroundStyle(SipColor.textPrimary)
                        .contentTransition(.numericText(value: Double(model.percentToday)))
                }
                bigValue(counted: counted, goal: goal)
                Text(left(counted: counted, goal: goal)).font(SipFont.footnote).foregroundStyle(SipColor.textPrimary)
                row {
                    if let label = model.pace.label(in: model.unit) {
                        Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(SipColor.textPrimary)
                            .padding(.horizontal, SipSpace.m).padding(.vertical, SipSpace.s)
                            .background(SipColor.paceFill, in: .capsule)
                            .accessibilityIdentifier("04.pace")
                    }
                    if model.goal.hotDayML > 0 {
                        Text("Hot day: +\(model.fmt(model.goal.hotDayML))").font(.subheadline.weight(.semibold))
                            .foregroundStyle(SipColor.ink)
                            .padding(.horizontal, SipSpace.m).padding(.vertical, SipSpace.s)
                            // Solid, not translucent: ink over a see-through fill went dark-on-dark over the dark-mode water.
                            .background(SipColor.warmth, in: .capsule)
                    }
                }
                .padding(.top, SipSpace.xs)
            }
            .padding(SipSpace.l)
            .animation(SipMotion.rise, value: counted)
            .allowsHitTesting(false)
        }
        .frame(minHeight: 340)
        .background(SipColor.surfaceRaised)
        .clipShape(.rect(cornerRadius: SipRadius.bigCard))
        .contentShape(.rect(cornerRadius: SipRadius.bigCard))
        .onTapGesture(coordinateSpace: .local) { point in
            if !reduceMotion {
                let ripple = Ripple(point: point)
                ripples.append(ripple)
                Task {
                    try? await Task.sleep(for: .seconds(0.8))
                    ripples.removeAll { $0.id == ripple.id }
                }
            }
            withAnimation(SipMotion.rise) { _ = model.log(.water, volumeML: model.profile.glassML) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Hydration, \(counted.formatted()) of \(goal.formatted()) millilitres, \(model.percentToday) percent")
        .accessibilityHint("Double tap to log \(model.fmt(model.profile.glassML))")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("04.vessel")
    }

    @ViewBuilder private func bigValue(counted: Int, goal: Int) -> some View {
        switch model.profile.progressStyle {
        case .amount:
            HStack(alignment: .firstTextBaseline, spacing: SipSpace.xs) {
                BigNumber(value: counted, unit: model.unit)
                Text(Units.suffix(model.unit)).font(SipFont.title)
            }
            .foregroundStyle(SipColor.textPrimary)
        case .percent:
            Text("\(model.percentToday)%").scaledFont(72, weight: .bold, design: .rounded)
                .foregroundStyle(SipColor.textPrimary).minimumScaleFactor(0.5)
        case .glassesLeft:
            let glasses = Int((Double(max(0, goal - counted)) / Double(max(model.profile.glassML, 1))).rounded(.up))
            Text(glasses == 0 ? "Done" : "\(glasses) glass\(glasses == 1 ? "" : "es") left")
                .scaledFont(44, weight: .bold, design: .rounded).foregroundStyle(SipColor.textPrimary).minimumScaleFactor(0.5)
        }
    }

    private func left(counted: Int, goal: Int) -> String {
        counted >= goal ? "of \(model.fmt(goal)) · goal reached"
                        : "of \(model.fmt(goal)) · \(model.fmt(goal - counted)) left"
    }
}

/// 58: a ring spreads from the touch point and a label floats up.
private struct RippleView: View {
    @Environment(AppModel.self) private var model
    let point: CGPoint
    @State private var grown = false

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(grown ? 0 : 0.8), lineWidth: 3)
                .frame(width: grown ? 180 : 10, height: grown ? 180 : 10)
            Text("+\(model.fmt(model.profile.glassML))").font(.headline).foregroundStyle(SipColor.ink)
                .offset(y: grown ? -60 : -10).opacity(grown ? 0 : 1)
        }
        .position(point)
        .onAppear { withAnimation(.easeOut(duration: 0.7)) { grown = true } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 16: first open after wake time before any log.
private struct MorningCard: View {
    @Environment(AppModel.self) private var model

    /// The card shows until the first log, which can be late in the day.
    private var greeting: String {
        switch model.minuteOfDay {
        case ..<(12 * 60): "Good morning"
        case ..<(17 * 60): "Good afternoon"
        default: "Good evening"
        }
    }

    var body: some View {
        let glass = SipConfig.wakeUpGlassML.value
        VStack(alignment: .leading, spacing: SipSpace.m) {
            Text("FRESH DAY").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
            Text(greeting).font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
            Text(model.fmt(0)).font(SipFont.title).foregroundStyle(SipColor.textPrimary)
            if model.minuteOfDay < 9 * 60, !model.reef.foundIDs.contains("clownFish") {
                Label("A Clown Fish joins if you log before 9 AM.", systemImage: "fish.fill")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textPrimary)
            }
            SipCard {
                HStack {
                    Text("Today's goal").font(SipFont.row).foregroundStyle(SipColor.textSecondary)
                    Spacer()
                    Text(model.fmt(model.goalML)).font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                    NavigationLink("Why", value: Route.goalExplainer).font(.subheadline.weight(.semibold)).minTapTarget()
                }
            }
            Button("Log my first glass, \(model.fmt(glass))") { model.log(.water, volumeML: glass) }
                .buttonStyle(.sipPrimary)
                .accessibilityIdentifier("16.firstGlass")
        }
        .padding(SipSpace.l)
        .background(SipColor.surface.opacity(0.85), in: .rect(cornerRadius: SipRadius.bigCard))
    }
}

/// 17: after quiet hours start, or once the goal is done late in the day.
private struct NightCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let done = model.countedToday >= model.goalML
        VStack(alignment: .leading, spacing: SipSpace.m) {
            Text(done ? "Goal done. Rest easy." : "Time to wind down.")
                .font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
            Text("Your reef is asleep. \(model.fishToday) fish, \(model.reef.corals) coral\(model.reef.corals == 1 ? "" : "s").")
                .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
            SipCard {
                VStack(alignment: .leading, spacing: SipSpace.xs) {
                    Text("Today").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    Text(model.fmt(model.countedToday)).font(SipFont.title).foregroundStyle(SipColor.textPrimary)
                    Text("\(model.percentToday)% of goal").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
            }
            Label("Quiet until \(clock(model.profile.reminders.quietUntilMinutes))", systemImage: "moon.fill")
                .font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
            Text("No reminders. A small glass by the bed is fine.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            Button("Log a glass") { model.moment = .log }.buttonStyle(.sipSecondary)
        }
        .padding(SipSpace.l)
        .background(SipColor.surface.opacity(0.85), in: .rect(cornerRadius: SipRadius.bigCard))
    }
}

private struct QuickAddRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))
        layout {
            quick(250, label: "Glass", id: "04.quickAdd250")
            quick(500, label: "Bottle", id: "04.quickAdd500")
            Button { model.moment = .log } label: {
                VStack(spacing: 2) {
                    Text("Other").font(.headline)
                    Text("Tea, coffee…").font(.caption)
                }
                .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(SipButtonStyle(kind: .secondary))
            .accessibilityIdentifier("04.other")
        }
    }

    private func quick(_ ml: Int, label: String, id: String) -> some View {
        Button {
            withAnimation(SipMotion.rise) { _ = model.log(.water, volumeML: ml) }
        } label: {
            VStack(spacing: 2) {
                Text("+ \(Units.number(ml, model.unit))").font(.headline.monospacedDigit())
                Text(label).font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(.sipPrimary)
        .accessibilityLabel("Log \(ml) millilitres of water")
        .accessibilityHint("Adds to today")
        .accessibilityIdentifier(id)
    }
}

/// The next planned sip with its reason (C-10: Undo lives on the toast, not here).
private struct NextSipCard: View {
    @Environment(AppModel.self) private var model
    let nudge: PlannedNudge

    var body: some View {
        NavigationLink(value: Route.rhythm) {
            SipCard {
                HStack(spacing: SipSpace.m) {
                    Image(systemName: "clock.fill").foregroundStyle(SipColor.link).font(.title3).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Next sip at \(clock(nudge.minuteOfDay))").font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                        Text(model.preRun.map { "Before your run · \(model.fmt($0.remainingML)) to top up" }
                             ?? "About \(model.fmt(nudge.suggestedML)) keeps you on pace")
                            .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows your rhythm for today")
    }
}

private struct PausedCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        SipCard {
            HStack {
                Label("Nudges paused until tomorrow", systemImage: "bell.slash.fill").font(SipFont.row)
                Spacer()
                Button("Resume") { model.pauseNudgesToday(false) }.font(.subheadline.weight(.semibold))
            }
        }
    }
}

/// 57: counted amount per drink group.
private struct TodayMixCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let mix = InsightsEngine.mix(model.todayEntries)
        let total = max(1, mix.reduce(0) { $0 + $1.ml })
        SipCard {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("Today's mix").font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(mix, id: \.group) { item in
                            Rectangle().fill(mixColor(item.group))
                                .frame(width: max(4, (geo.size.width - CGFloat(mix.count * 2)) * CGFloat(item.ml) / CGFloat(total)))
                        }
                    }
                    .clipShape(.capsule)
                }
                .frame(height: 12)
                .accessibilityHidden(true)
                ForEach(mix, id: \.group) { item in
                    HStack {
                        Circle().fill(mixColor(item.group)).frame(width: 10, height: 10)
                        Text(item.group).font(SipFont.row)
                        Spacer()
                        Text(model.fmt(item.ml)).font(SipFont.row.monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                }
                Text("Counted by how much water each drink holds.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            }
        }
        .accessibilityIdentifier("screen.57")
    }

    private func mixColor(_ group: String) -> Color {
        switch group {
        case "Water": SipColor.accentWater
        case "Tea and coffee": Color(hex: 0xC98B4A)
        case "Milk and juice": SipColor.warmth
        default: SipColor.danger
        }
    }
}

/// 59: hot day. Shimmer loops for 3 s; Reduce Motion hides it.
private struct HeatDayCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SipCard {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                HStack {
                    Image(systemName: "sun.max.fill").foregroundStyle(SipColor.warmth)
                    Text("Hot day, \(Int((model.weather.snapshot?.maxTempC ?? 0).rounded()))° at peak").font(SipFont.headline)
                    Spacer()
                    NavigationLink("Why", value: Route.goalExplainer).font(.subheadline.weight(.semibold)).minTapTarget()
                }
                Text("Your goal is \(model.fmt(model.goalML)) today, \(model.fmt(model.goal.hotDayML)) more than usual. Most of it lands in the afternoon.")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                WeatherAttribution()
            }
            // The shimmer sits behind the text (inside the card's own padding) so it never lowers text contrast.
            .background {
                if !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                        let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3
                        LinearGradient(colors: [.clear, SipColor.warmth.opacity(0.18), .clear],
                                       startPoint: UnitPoint(x: phase * 2 - 1, y: 0), endPoint: UnitPoint(x: phase * 2, y: 1))
                            .clipShape(.rect(cornerRadius: SipRadius.card))
                            .allowsHitTesting(false)
                    }
                    .padding(-SipSpace.l)
                    .accessibilityHidden(true)
                }
            }
        }
        .accessibilityIdentifier("screen.59")
    }
}

/// Apple Weather mark and legal link wherever weather data shows (G-08).
struct WeatherAttribution: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        // At accessibility sizes the link gets its own line, so "Weather" never breaks mid-word.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            HStack(spacing: 4) {
                Image(systemName: "apple.logo").font(.caption2)
                Text("Weather").font(.caption2.weight(.semibold))
            }
            // Primary and underlined: the default link tint is too faint at caption size over the warm card.
            Link("Data sources", destination: model.weather.attributionURL).font(.caption2).underline()
                .foregroundStyle(SipColor.textPrimary).minTapTarget()
        }
        .foregroundStyle(SipColor.textSecondary)
    }
}

/// 75: the morning after a light day. Never guilt.
private struct LightDayCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let frozen = model.history.dropLast().last?.frozen ?? false
        SipCard {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                HStack {
                    Text("Yesterday was a light day").font(SipFont.headline)
                    Spacer()
                    Button { model.updateProfile { $0.lightDayShownKey = model.todayKey } } label: { Image(systemName: "xmark").minTapTarget() }
                        .accessibilityLabel("Dismiss")
                }
                Text(frozen ? "Nothing is lost. A streak freeze kept your \(model.streakYesterday)-day streak, and your reef is intact."
                            : "Nothing is lost. Your reef is intact and today is a fresh start.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                Text("\(model.freezes.freezesLeft) freeze\(model.freezes.freezesLeft == 1 ? "" : "s") left this week")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                Button("Start today with a glass") {
                    model.log(.water, volumeML: model.profile.glassML)
                    model.updateProfile { $0.lightDayShownKey = model.todayKey }
                }
                .buttonStyle(.sipPrimary)
            }
        }
        .accessibilityIdentifier("screen.75")
    }
}

private struct StreakRiskBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { model.moment = .streakRisk } label: {
            SipCard {
                HStack {
                    Image(systemName: "flame.fill").foregroundStyle(SipColor.warmth)
                    Text("\(model.fmt(StreakEngine.neededForStreak(countedML: model.countedToday, goalML: model.goalML))) keeps your \(model.streakYesterday)-day streak")
                        .font(SipFont.row).foregroundStyle(SipColor.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct SafetyBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { model.moment = .safety } label: {
            SipCard {
                Label("Nudges are paused for today. Tap to read why.", systemImage: "info.circle.fill")
                    .font(SipFont.row).foregroundStyle(SipColor.textPrimary)
            }
        }
        .buttonStyle(.plain)
    }
}

/// 42: offline banner. Drinks always save on the phone.
struct OfflineBanner: View {
    var body: some View {
        Label("You're offline. Drinks save here and sync later.", systemImage: "wifi.slash")
            .font(SipFont.footnote).foregroundStyle(SipColor.textPrimary)
            .padding(SipSpace.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 14))
    }
}

/// Time-of-day sky (WOW-12), static gradient interpolated by the hour.
struct SkyBackground: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let hour = Double(model.minuteOfDay) / 60
        let warmth = max(0, 1 - abs(hour - 18) / 3) * (scheme == .dark ? 0.15 : 0.35)
        LinearGradient(colors: [SipColor.accentWater.opacity(scheme == .dark ? 0.25 : 0.18),
                                SipColor.warmth.opacity(warmth), SipColor.surface],
                       startPoint: .top, endPoint: .center)
            .background(SipColor.surface)
    }
}
