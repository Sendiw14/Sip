import Charts
import SipCore
import SwiftUI

// MARK: - 07 Weekly recap

/// Last full week (Monday to Sunday) against the week before it. S0405: a short story page underwater.
struct WeeklyRecapView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// True when it opens as its own sheet (a close button) rather than pushed (a back button).
    var closes = false

    var body: some View {
        // On Sunday the week ending today is the recap; other days show the last full week.
        let isSunday = DayBucketing.weekday(of: model.todayKey) == 1
        let start = isSunday ? model.weekKeyStart : DayBucketing.key(model.weekKeyStart, addingDays: -7)
        let end = DayBucketing.key(start, addingDays: 6)
        let prevStart = DayBucketing.key(start, addingDays: -7)
        let week = model.history.filter { $0.dayKey >= start && $0.dayKey <= end }
        let prev = model.history.filter { $0.dayKey >= prevStart && $0.dayKey < start }
        let total = week.reduce(0) { $0 + $1.countedML }
        let delta = total - prev.reduce(0) { $0 + $1.countedML }
        let glasses = total / 300
        let amount = model.fmtLong(total).split(separator: " ", maxSplits: 1).map(String.init)
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("YOUR WEEK · \(label(start).uppercased()) TO \(label(end).uppercased())").sipText(.goalLabel)
                Text("This week you drank").sipText(.rowTitle)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(amount.first ?? "").sipText(.heroNumber).lineLimit(1).minimumScaleFactor(0.5)
                    if amount.count > 1 { Text(amount[1]).sipText(.heroUnit) }
                }
                .accessibilityElement(children: .combine)
                Text(prev.isEmpty ? "About \(glasses) glasses."
                                  : "About \(glasses) glasses, and \(model.fmtLong(abs(delta))) \(delta >= 0 ? "more" : "less") than last week.")
                    .sipText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                Chart(week, id: \.dayKey) { day in
                    BarMark(x: .value("Day", day.dayKey), y: .value("ml", day.countedML), width: .ratio(0.7))
                        .foregroundStyle(.white.opacity(day.isGoalDay ? 0.95 : 0.55))
                        .cornerRadius(10)
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 120)
                .padding(.top, SipSpace.s)
                // One element that reads each day in words, instead of seven tiny bars named by key.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Daily amounts for the week")
                .accessibilityValue(week.map { day in
                    let name = Calendar.current.weekdaySymbols[DayBucketing.weekday(of: day.dayKey) - 1]
                    return "\(name) \(model.fmt(day.countedML))\(day.isGoalDay ? ", goal" : "")"
                }.joined(separator: ". "))
                HStack(spacing: SipSpace.s) {
                    chip("checkmark.circle.fill", "\(week.filter(\.isGoalDay).count) of 7 goal days")
                    chip("flame.fill", "\(model.streak) day streak")
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: SipSpace.s) {
                NavigationLink(value: Route.share(.streak)) { Text("Share") }.buttonStyle(.sipOnScene)
                NavigationLink(value: Route.year) { Text("Next") }.buttonStyle(.sipGlassDark)
            }
            .padding(.horizontal, SipSpace.floatingMargin).padding(.bottom, SipSpace.s)
        }
        .background { StoryBackdrop() }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, alignment: .leading) {
            RoundGlassButton(symbol: closes ? "xmark" : "chevron.left", label: closes ? "Close" : "Back") { dismiss() }
                .padding(.horizontal, SipSpace.floatingMargin)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("screen.07")
    }

    private func chip(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).sipText(.caption).foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(GlassCapsuleButtonStyle.tint, in: .capsule)
            .sipGlass(.dark, in: .capsule)
    }

    private func label(_ key: String) -> String {
        DayBucketing.date(for: key)?.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US"))) ?? key
    }
}

// MARK: - 20 Rhythm

/// Today's planned nudges with their reasons, from ReminderPlanner.
struct RhythmView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let plan = model.plan
        List {
            Section {
                ForEach(Array(plan.enumerated()), id: \.offset) { _, nudge in
                    let reason = nudge.reason.isEmpty ? "Steady sip" : nudge.reason
                    let icon = Self.icon(reason, held: nudge.held)
                    HStack(spacing: SipSpace.s) {
                        SettingLabel(symbol: icon.symbol, tint: icon.tint, title: reason,
                                     subtitle: clock(nudge.minuteOfDay) + (nudge.held ? " · No nudge, it waits quietly" : ""))
                        Spacer(minLength: SipSpace.s)
                        if !nudge.held { SettingValue(model.fmt(nudge.suggestedML)) }
                    }
                    .accessibilityElement(children: .combine)
                    .settingRow()
                }
            } header: {
                ListNote("Nudges planned around your day, workouts and the weather.")
            }
            Section {
                Group {
                    // A statement, not a switch: quiet hours are set in Nudge limits (D-102).
                    SettingLabel(title: "Quiet after \(clock(model.profile.reminders.quietFromMinutes)) for better sleep")
                    SettingToggle("Quiet during meetings and Focus", isOn: Binding(get: { model.profile.reminders.quietInMeetings },
                                                                                set: { v in model.updateProfile { $0.reminders.quietInMeetings = v } }))
                    SettingToggle("Adapt to heat and workouts", isOn: Binding(get: { model.profile.reminders.adaptToHeat },
                                                                           set: { v in model.updateProfile { $0.reminders.adaptToHeat = v } }))
                }
                .settingRow()
            } footer: {
                ListNote("Meetings are held quietly when Focus is on. Sip does not read your calendar.")
            }
        }
        .navigationTitle("Rhythm")
        .plainList()
        .settingList()
        .accessibilityIdentifier("screen.20")
    }

    /// The pack's tile per kind of nudge.
    static func icon(_ reason: String, held: Bool) -> (symbol: String, tint: Color) {
        if held { return ("calendar", SipColor.textSecondary) }
        if reason.hasPrefix("Wake") { return ("sunrise.fill", SipColor.warmth) }
        if reason.hasPrefix("Last") { return ("moon.fill", SipColor.violet) }
        if reason.contains("run") || reason.contains("workout") || reason == "Recovery" { return ("figure.run", SipColor.coral) }
        return ("drop.fill", SipColor.action)
    }
}

// MARK: - 21 Thirst forecast (Plus)

struct ThirstForecastView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Thirst forecast").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                        Text("Your need, hour by hour").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    if let f = model.forecast {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Units.number(f.goalML, model.unit)).sipText(.statHero).foregroundStyle(SipColor.textPrimary)
                            Text(Units.suffix(model.unit)).sipText(.heroUnit).foregroundStyle(SipColor.textPrimary)
                            Spacer(minLength: 0)
                            if f.deltaML != 0 {
                                Label("\(f.deltaML > 0 ? "+" : "−")\(abs(f.deltaML)) today", systemImage: "sun.max.fill")
                                    .sipText(.caption).foregroundStyle(SipColor.ink)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Color(hex: 0xFFF1D6), in: .capsule)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        Chart(f.hourlyML, id: \.hour) { h in
                            AreaMark(x: .value("Hour", h.hour), y: .value("ml", h.ml))
                                .foregroundStyle(LinearGradient(colors: [SipColor.accentWater.opacity(0.45), SipColor.warmth.opacity(0.35), SipColor.accentWater.opacity(0.25)],
                                                                startPoint: .leading, endPoint: .trailing))
                                .interpolationMethod(.catmullRom)
                            LineMark(x: .value("Hour", h.hour), y: .value("ml", h.ml))
                                .foregroundStyle(SipColor.action).lineStyle(StrokeStyle(lineWidth: 2.5)).interpolationMethod(.catmullRom)
                            if h.hour == model.minuteOfDay / 60 {
                                RuleMark(x: .value("Now", h.hour)).foregroundStyle(SipColor.textSecondary.opacity(0.6))
                                    .annotation(position: .top) { Text("Now").sipText(.caption).foregroundStyle(SipColor.textPrimary) }
                                PointMark(x: .value("Now", h.hour), y: .value("ml", h.ml)).symbolSize(70).foregroundStyle(SipColor.action)
                            }
                        }
                        .chartYAxis(.hidden)
                        .chartXScale(domain: (f.hourlyML.first?.hour ?? 7)...(f.hourlyML.last?.hour ?? 22))
                        .chartXAxis {
                            AxisMarks(values: [7, 12, 17, 22]) { v in
                                AxisValueLabel { Text(v.as(Int.self).map { clock($0 * 60) } ?? "") }
                            }
                        }
                        .frame(height: 180)
                        .drawIn()
                        .accessibilityLabel("Hourly need peaking at \(clock(f.peakHour * 60))")
                        Text("What shaped it").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                        ListCard(fill: SipColor.cardSoft) {
                            ForEach(f.rows) { row in
                                let icon = Self.icon(row.title)
                                HStack(spacing: SipSpace.m) {
                                    IconTile(symbol: icon.0, accent: icon.1)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(row.title).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                                        Text(row.detail).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    if let d = row.deltaML { Text("+\(model.fmt(d))").sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary) }
                                }
                                .frame(minHeight: 54)
                                .accessibilityElement(children: .combine)
                                if row.id != f.rows.last?.id { Divider().padding(.leading, 48) }
                            }
                        }
                        WeatherAttribution()
                    } else {
                        EmptyStateView(symbol: "sun.max", title: "Turn on local weather",
                                       message: "The forecast needs today's temperature. Sip asks for an approximate location only.",
                                       actionTitle: "Use my location") {
                            Task {
                                await model.weather.requestPermission()
                                model.updateProfile { $0.weatherOn = true }
                                await model.weather.refresh(enabled: true)
                            }
                        }
                    }
                    Text("Uses weather and Apple Health on your iPhone. This is general guidance, not medical advice.")
                        .sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                }
                .padding(.horizontal, SipSpace.margin)
            }
            .background { PlainBackdrop() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, alignment: .leading) {
                RoundGlassButton(symbol: "xmark", label: "Close", recipe: .light) { dismiss() }
                    .padding(.horizontal, SipSpace.floatingMargin).padding(.top, SipSpace.s)
            }
        }
        .accessibilityIdentifier("screen.21")
    }

    /// Real icons for the factor rows (F-04): heat, a run, coffee; anything else is water.
    static func icon(_ title: String) -> (String, Color) {
        if title == "Heat" { return ("sun.max.fill", SipColor.warmth) }
        if title.hasPrefix("Run") { return ("figure.run", SipColor.coral) }
        if title.contains("coffee") { return ("cup.and.saucer.fill", SipColor.brown) }
        return ("drop.fill", SipColor.action)
    }
}

// MARK: - 22 Energy check-in

struct EnergyCheckInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var level: Int?

    var body: some View {
        let checkIns = model.profile.energyCheckIns
        let high = checkIns.filter { $0.countedBy2PM >= EnergyEngine.splitML.value }.map(\.level)
        let low = checkIns.filter { $0.countedBy2PM < EnergyEngine.splitML.value }.map(\.level)
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("3:00 PM CHECK-IN").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                Text("How is your energy right now?").font(SipFont.largeTitle)
                // One row when the words fit whole, otherwise 3 + 2, otherwise one per line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SipSpace.s) { chips(1...5) }
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        HStack(spacing: SipSpace.s) { chips(1...3) }
                        HStack(spacing: SipSpace.s) { chips(4...5) }
                    }
                    VStack(alignment: .leading, spacing: SipSpace.s) { chips(1...5) }
                }
                if let noticed = EnergyEngine.noticed(checkIns) {
                    SipCard {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("WHAT SIP NOTICED").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            Text(noticed).font(SipFont.headline)
                            HStack {
                                StatTile(title: "Below 1.5 L", value: avg(low))
                                StatTile(title: "Above 1.5 L", value: avg(high))
                            }
                            Text("Based on \(checkIns.count) check-ins. A pattern, not medical advice.").font(SipFont.footnote)
                        }
                    }
                } else {
                    Text("After \(EnergyEngine.minCheckIns.value) check-ins, Sip shows whether your water and energy move together. \(checkIns.count) so far.")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                Button("Save check-in") { save(logGlass: false) }.buttonStyle(.sipPrimary).disabled(level == nil)
                Button("Log a glass and save") { save(logGlass: true) }.buttonStyle(.sipSecondary).disabled(level == nil)
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Energy")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.22")
    }

    private func avg(_ levels: [Int]) -> String {
        levels.isEmpty ? "–" : "\((Double(levels.reduce(0, +)) / Double(levels.count)).formatted(.number.precision(.fractionLength(1)))) of 5"
    }

    private func chips(_ range: ClosedRange<Int>) -> some View {
        ForEach(range, id: \.self) { i in
            SipChip(title: EnergyEngine.levels[i - 1], selected: level == i) { level = i }.fixedSize()
        }
    }

    private func save(logGlass: Bool) {
        guard let level else { return }
        model.saveCheckIn(level: level)
        if logGlass { model.log(.water, volumeML: model.profile.glassML) }
        dismiss()
    }
}

// MARK: - 33 Your year in water

/// 33 Your year (S0406): one number, one comparison, two stat cards and two buttons, underwater.
struct YearInWaterView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let y = year
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("SIP \(String(y.year))").sipText(.goalLabel)
                Text("This year you drank").sipText(.rowTitle)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // Follows the unit setting (4.4): "69.2 L", "2,333 oz", "292.3 cups".
                    let total = model.fmtLong(y.totalML).split(separator: " ", maxSplits: 1).map(String.init)
                    Text(total.first ?? "").sipText(.heroNumber).lineLimit(1).minimumScaleFactor(0.5)
                    Text(total.count > 1 ? total[1] : "").sipText(.heroUnit)
                }
                .accessibilityElement(children: .combine)
                Text(y.bathtubs >= 1 ? "That's about \(bathtubWords(y.bathtubs)), filled one sip at a time."
                                     : "That's \(Int(y.bathtubs * 100)) percent of a bathtub, filled one sip at a time.")
                    .sipText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: SipSpace.s) {
                    GlassStat(title: "Best month", value: y.bestMonth.map { Calendar.current.monthSymbols[$0.month - 1] } ?? "–")
                    GlassStat(title: "Longest streak", value: "\(y.longestStreak) day\(y.longestStreak == 1 ? "" : "s")")
                }
                .padding(.top, SipSpace.s)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: SipSpace.s) {
                NavigationLink(value: Route.share(.year)) { Text("Share your year") }.buttonStyle(.sipOnScene)
                NavigationLink(value: Route.yearReef) { Text("Your year in the reef") }.buttonStyle(.sipGlassDark)
            }
            .padding(.horizontal, SipSpace.floatingMargin).padding(.bottom, SipSpace.s)
        }
        .background { StoryBackdrop() }
        .glassBackBar(.dark)
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("screen.33")
    }

    private var year: YearReplay.Year {
        YearReplay.year(Int(model.todayKey.prefix(4)) ?? 2026, history: model.history, entries: model.entries, pearlKeys: Set(model.pearlKeys))
    }

    private func bathtubWords(_ n: Double) -> String {
        let r = Int(n.rounded())
        return r == 1 ? "one bathtub" : "\(r.formatted(.number.notation(.compactName))) bathtubs"
    }
}

// MARK: - 62 Your year in the reef

/// 62 Year in the reef (S0407): the reef rebuilt for the chosen month fills the screen; the card scrubs months.
struct YearInReefView: View {
    @Environment(AppModel.self) private var model
    @State private var month = 1
    /// Its own world: the replay shows the fish of the chosen month, not today's (TU3.06).
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some View {
        let y = YearReplay.year(Int(model.todayKey.prefix(4)) ?? 2026, history: model.history, entries: model.entries, pearlKeys: Set(model.pearlKeys))
        let upTo = y.months.prefix(month)
        let goalDays = upTo.reduce(0) { $0 + $1.goalDays }
        let name = Calendar.current.monthSymbols[month - 1]
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("YOUR YEAR IN THE REEF").sipText(.goalLabel)
            Text("From one shell to a lagoon").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
            Spacer(minLength: SipSpace.xl)
            VStack(alignment: .leading, spacing: SipSpace.s) {
                HStack {
                    Text(name).sipText(.rowTitle)
                    Spacer()
                    Text("Drag to replay the year").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                }
                Slider(value: Binding(get: { Double(month) }, set: { month = Int($0.rounded()) }), in: 1...12, step: 1) { Text("Month") }
                    .tint(SipColor.action)
                    .accessibilityValue(name)
                HStack(spacing: SipSpace.s) {
                    stat("goal days", "\(goalDays)")
                    stat("fish", "\(upTo.reduce(0) { $0 + $1.fish })")
                    stat("pearls", "\(upTo.reduce(0) { $0 + $1.pearls })")
                }
            }
            .foregroundStyle(SipColor.ink)
            .padding(SipSpace.l)
            .sipGlass(.lightSolid, in: .rect(cornerRadius: SipRadius.glassCard))
            .environment(\.colorScheme, .light)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, SipSpace.floatingMargin)
        .padding(.top, SipSpace.s)
        .padding(.bottom, SipSpace.m)
        .background {
            ZStack(alignment: .top) {
                SceneView(camera: .garden, lighting: model.profile.reefTheme.sceneLighting, corals: min(goalDays / 5, 8))
                    .onChange(of: upTo.last?.fish ?? 0, initial: true) { _, fish in
                        world.sync(fishCount: min(fish, 6), foundIDs: model.reef.foundIDs)
                    }
                LinearGradient(colors: [Color(hex: 0x0B2A6B).opacity(0.6), .clear], startPoint: .top, endPoint: .center)
            }
            .environment(world)
            .ignoresSafeArea()
            .accessibilityElement()
            .accessibilityLabel("Reef in \(name)")
        }
        .glassBackBar(.dark)
        .onAppear { month = Int(model.todayKey.dropFirst(5).prefix(2)) ?? 12 }
        .accessibilityIdentifier("screen.62")
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).sipText(.caption).foregroundStyle(SipColor.textSecondary)
            Text(value).sipText(.statValue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 34 Share

/// Renders a share card with ImageRenderer. The card holds only what the person chooses to share.
struct ShareCardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @State var initial: ShareContent
    @State private var style = 0
    @State private var saved = false

    static let styles: [(name: String, bg: [UInt32], fg: Color)] = [
        ("Ocean", [0x2E8FEA, 0x0B3F9E], .white), ("Paper", [0xFBF7EF, 0xF0E8D8], Color(hex: 0x0B2545)), ("Sunset", [0xFFB06A, 0xFF5A6E], .white),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: SipSpace.l) {
                Text("Share your \(initial.title.lowercased())").sipText(.largeTitle).foregroundStyle(SipColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                card.frame(width: 300, height: 400).clipShape(.rect(cornerRadius: 28)).shadow(radius: 12, y: 6)
                    .accessibilityElement(children: .combine)
                Picker("Style", selection: $style) {
                    ForEach(Self.styles.indices, id: \.self) { Text(Self.styles[$0].name).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Content", selection: $initial) {
                    ForEach(ShareContent.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if let image = rendered {
                    ShareLink(item: image, preview: SharePreview("Sip", image: image)) { Label("Share", systemImage: "square.and.arrow.up") }
                        .buttonStyle(.sipPrimary)
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
        }
        .background { SkyBackdrop() }
        .glassBackBar()
        .accessibilityIdentifier("screen.34")
    }

    private var rendered: Image? {
        let renderer = ImageRenderer(content: card.frame(width: 300, height: 400).environment(model))
        renderer.scale = displayScale
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    /// S0803: a still of the person's reef from the pack art: coral and kelp at the foot, two of their fish.
    /// Plain images, so `ImageRenderer` draws it the same as the screen (the live scene caches layers asynchronously).
    private var reefArt: some View {
        let found = ReefCatalog.species.filter { model.reef.foundIDs.contains($0.id) }.compactMap { species -> String? in
            if case .art(let name) = ArtRegistry.source(for: species.id) { return name } else { return nil }
        }
        let fish = Array((found + ["blue-tang", "clown-fish"]).prefix(2))
        return ZStack {
            Image("kelp").resizable().scaledToFit().frame(height: 190).position(x: 275, y: 330)
            Image("staghorn-pink").resizable().scaledToFit().frame(width: 96).position(x: 48, y: 352)
            Image(fish[0]).resizable().scaledToFit().frame(width: 64).position(x: 222, y: 262)
            Image(fish[1]).resizable().scaledToFit().frame(width: 38).position(x: 84, y: 300)
        }
        .frame(width: 300, height: 400)
        .accessibilityHidden(true)
    }

    private var card: some View {
        let s = Self.styles[style]
        let name = model.profile.displayName
        return ZStack {
            LinearGradient(colors: s.bg.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)
            reefArt
            VStack(spacing: SipSpace.m) {
                Text("sip").scaledFont(28, weight: .heavy, design: .rounded)
                Spacer()
                switch initial {
                case .streak:
                    Text("\(model.streak)").scaledFont(110, weight: .bold, design: .rounded)
                    Text("day streak").font(.title2.weight(.semibold))
                case .year:
                    Text("\(model.totalCountedML / 1_000)").scaledFont(96, weight: .bold, design: .rounded)
                    Text("litres this year").font(.title2.weight(.semibold))
                case .reefdex:
                    Text("\(model.reef.foundIDs.count)/\(ReefCatalog.species.count)").scaledFont(80, weight: .bold, design: .rounded)
                    Text("species found").font(.title2.weight(.semibold))
                }
                Spacer()
                Text([name.isEmpty ? nil : name, model.now.formatted(.dateTime.month(.wide).year())].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote)
            }
            .padding(SipSpace.xl)
            .foregroundStyle(s.fg)
        }
    }
}
