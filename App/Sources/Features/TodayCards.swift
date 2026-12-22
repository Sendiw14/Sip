import SipCore
import SwiftUI

/// 04, 04b, 56, 16, 17, 57, 58, 59, 24 and 75: one view, rendered from state.
struct EntryRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let entry: DrinkEntry
    var showDate = false
    var style: Style = .standard

    /// `compact`: the Day list (S0403), small sub-line and a bold amount. `search`: the search list (S0410),
    /// icon tiles tinted by drink and a quiet amount.
    enum Style { case standard, compact, search }

    var body: some View {
        Group {
            if style == .standard, !typeSize.isAccessibilitySize {
                SipRow(symbol: entry.kind.symbolName, title: entry.kind.displayName, subtitle: subtitle) {
                    Text(model.fmt(entry.volumeML)).font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(SipColor.textPrimary)
                }
            } else {
                // At accessibility sizes the amount goes under the name, which then keeps its words whole.
                let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(spacing: SipSpace.m))
                row {
                    // The decorative icon gives its width to the text there.
                    if !typeSize.isAccessibilitySize {
                        IconTile(symbol: entry.kind.symbolName, accent: style == .search ? Self.accent(entry.kind) : SipColor.action,
                                 size: style == .search ? SipSize.iconTile : SipSize.iconTileSmall + 2)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.kind.displayName).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                        Text(subtitle).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(model.fmt(entry.volumeML)).sipText(style == .search ? .body : .rowTitleSmall).monospacedDigit()
                        .foregroundStyle(style == .search ? SipColor.textSecondary : SipColor.textPrimary)
                }
                .padding(.vertical, typeSize.isAccessibilitySize ? 6 : 0)
                .frame(minHeight: style == .search ? 59 : 52)
                .contentShape(.rect)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.kind.displayName), \(Units.spoken(entry.volumeML, model.unit)), \(entry.loggedAt.formatted(date: .omitted, time: .shortened)), counts as \(Units.number(entry.countedML, model.unit))")
        .accessibilityHint("Double tap to edit")
    }

    /// S0410 tints each drink: water blue, sparkling teal, tea sun, coffee brown (5.1 accents).
    static func accent(_ kind: DrinkKind) -> Color {
        switch kind {
        case .water: SipColor.action
        case .sparkling: SipColor.teal
        case .coconutWater: SipColor.success
        case .tea, .juice: SipColor.warmth
        case .coffee: SipColor.brown
        case .softDrink: SipColor.coral
        case .milk, .alcohol: SipColor.violet
        }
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

/// The next planned sip with its reason (C-10: Undo lives on the toast, not here).
struct NextSipCard: View {
    @Environment(AppModel.self) private var model
    let nudge: PlannedNudge

    var body: some View {
        // Only drinks in the window before the run count toward the top-up, so the card waits for it to open.
        let run = model.preRun.flatMap { plan in
            plan.remainingML > 0 && plan.runAt.timeIntervalSince(model.now) <= Double(PreRunPlan.windowMinutes.value) * 60 ? plan : nil
        }
        NavigationLink(value: Route.rhythm) {
            if let run {
                GlassCard(symbol: "figure.run", title: "Run at \(run.runAt.formatted(date: .omitted, time: .shortened))",
                          subtitle: "Before your run · \(model.fmt(run.remainingML)) to top up")
            } else {
                GlassCard(symbol: "clock.fill", title: "Next sip at \(clock(nudge.minuteOfDay))",
                          subtitle: "About \(model.fmt(nudge.suggestedML)) keeps you on pace")
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows your rhythm for today")
    }
}

/// 21: today's planned run, set and cleared on the forecast. The top-up, its nudge and the recovery follow `runAt`.
struct PlannedRunRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = model.timeZone
        // Later today only: up to 11:59 PM, and no row in the day's last minute.
        let last = (calendar.dateInterval(of: .day, for: model.now)?.end ?? model.now).addingTimeInterval(-60)
        let planned = model.profile.runAt.flatMap { $0 > model.now && $0 <= last ? $0 : nil }
        let stacked = typeSize.isAccessibilitySize
        let row = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.xs)) : AnyLayout(HStackLayout(spacing: SipSpace.m))
        return Group {
            if last > model.now {
                row {
                    // The decorative icon gives its width to the text there.
                    if !stacked { IconTile(symbol: "figure.run", accent: SipColor.coral) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Planned run").sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                        if planned == nil { Text("Later today, with a top-up before").sipText(.caption).foregroundStyle(SipColor.textSecondary) }
                    }
                    if !stacked { Spacer(minLength: 0) }
                    if let planned {
                        HStack(spacing: 0) {
                            DatePicker("Run time", selection: Binding(get: { planned }, set: { set($0) }),
                                       in: model.now...last, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                            Button { set(nil) } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(SipColor.textSecondary).minTapTarget()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Clear planned run")
                        }
                    } else {
                        Button { set(min(model.now.addingTimeInterval(3_600), last)) } label: {
                            Text("Set time").sipText(.rowTitleSmall).foregroundStyle(SipColor.link).minTapTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Set time for a planned run")
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            }
        }
    }

    private func set(_ date: Date?) { model.updateProfile { $0.runAt = date } }
}

struct PausedCard: View {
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
struct TodayMixCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let mix = InsightsEngine.mix(model.todayEntries)
        let total = max(1, mix.reduce(0) { $0 + $1.ml })
        // S0206: light glass over the dive, like the rows under it.
        VStack(alignment: .leading, spacing: 10) {
                Text("Today's mix").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                    // The pack drops the visible footnote; VoiceOver still explains the counting.
                    .accessibilityHint("Counted by how much water each drink holds.")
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
                VStack(spacing: SipSpace.s) {
                ForEach(mix, id: \.group) { item in
                    HStack {
                        Circle().fill(mixColor(item.group)).frame(width: 8, height: 8)
                        Text(item.group).sipText(.body).foregroundStyle(SipColor.textPrimary)
                        Spacer()
                        Text(model.fmt(item.ml)).sipText(.rowTitleSmall).monospacedDigit().foregroundStyle(SipColor.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
                }
        }
        .padding(.horizontal, SipSpace.l).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sipGlass(.light, in: .rect(cornerRadius: SipRadius.glassCard))
        .environment(\.colorScheme, .light)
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

/// 59: hot day. Shimmer loops for 3 s; Reduce Motion and Low Power hide it (M-12).
struct HeatDayCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SipCard {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                HStack {
                    Image(systemName: "sun.max.fill").foregroundStyle(SipColor.warmth)
                    Text("Hot day, \(Int((model.todayWeather?.maxTempC ?? 0).rounded()))° at peak").font(SipFont.headline)
                    Spacer()
                    NavigationLink("Why", value: Route.goalExplainer).font(.subheadline.weight(.semibold)).minTapTarget()
                }
                // No extra with a doctor's limit, your own goal, or heat adaptation off: never claim one.
                Text(model.goal.hotDayML > 0
                     ? "Your goal is \(model.fmt(model.goalML)) today, \(model.fmt(model.goal.hotDayML)) more than usual. Most of it lands in the afternoon."
                     : "Your goal stays at \(model.fmt(model.goalML)) today.")
                    .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                WeatherAttribution()
            }
            // The shimmer sits behind the text (inside the card's own padding) so it never lowers text contrast.
            .background {
                if !reduceMotion, ReefWorld.frameInterval == nil {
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

/// 75: the morning after a light day. Never guilt. S0209 draws one compact card; a tap opens the full card with
/// the dismiss button, the freezes left and "Start today with a glass", so nothing it offered is lost (D-78).
struct LightDayCard: View {
    @Environment(AppModel.self) private var model
    @Binding var expanded: Bool

    var body: some View {
        let frozen = model.history.dropLast().last?.frozen ?? false
        if expanded {
            full(frozen: frozen)
        } else {
            Button { withAnimation(SipMotion.tap) { expanded = true } } label: {
                GlassCard(symbol: frozen ? "snowflake" : "leaf.fill", title: "Yesterday was a light day",
                          subtitle: frozen ? "A streak freeze kept your \(model.streakYesterday)-day streak" : "Today is a fresh start")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows more")
            .accessibilityIdentifier("screen.75")
        }
    }

    private func full(frozen: Bool) -> some View {
        VStack(alignment: .leading) {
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
        .padding(SipSpace.l)
        .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
        .accessibilityIdentifier("screen.75")
    }
}

struct StreakRiskBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { model.moment = .streakRisk } label: {
            GlassCard(symbol: "flame.fill",
                      title: "\(model.fmt(StreakEngine.neededForStreak(countedML: model.countedToday, goalML: model.goalML))) keeps your \(model.streakYesterday)-day streak")
        }
        .buttonStyle(.plain)
    }
}

struct SafetyBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { model.moment = .safety } label: {
            GlassCard(symbol: "info.circle.fill", title: "Nudges are paused for today", subtitle: "Tap to read why.")
        }
        .buttonStyle(.plain)
    }
}

/// 42: offline banner. Drinks always save on the phone.
struct OfflineBanner: View {
    var body: some View {
        // S0210: one quiet line on glass; nothing is blocked.
        GlassChip(text: "You're offline. Drinks save here and sync later.", symbol: "wifi.slash", recipe: .lightSolid)
    }
}

/// Time-of-day sky (WOW-12), static gradient interpolated by the hour.