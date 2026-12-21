import Charts
import SipCore
import SwiftUI

// MARK: - 07 Weekly recap

/// Last full week (Monday to Sunday) against the week before it.
struct WeeklyRecapView: View {
    @Environment(AppModel.self) private var model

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
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("Your week · \(label(start)) to \(label(end))").font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
                Text("This week you drank").font(SipFont.title)
                Text(model.fmtLong(total)).scaledFont(64, weight: .bold, design: .rounded).foregroundStyle(SipColor.textPrimary)
                Text(prev.isEmpty ? "That's about \(glasses) glasses."
                                  : "That's about \(glasses) glasses, and \(model.fmtLong(abs(delta))) \(delta >= 0 ? "more" : "less") than last week.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                Chart(week, id: \.dayKey) { day in
                    BarMark(x: .value("Day", day.dayKey), y: .value("ml", day.countedML))
                        .foregroundStyle(day.isGoalDay ? SipColor.action : SipColor.accentWater.opacity(0.55))
                        .cornerRadius(6)
                }
                .chartXAxis(.hidden)
                .frame(height: 160)
                // One element that reads each day in words, instead of seven tiny bars named by key.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Daily amounts for the week")
                .accessibilityValue(week.map { day in
                    let name = Calendar.current.weekdaySymbols[DayBucketing.weekday(of: day.dayKey) - 1]
                    return "\(name) \(model.fmt(day.countedML))\(day.isGoalDay ? ", goal" : "")"
                }.joined(separator: ". "))
                HStack(spacing: SipSpace.m) {
                    StatTile(title: "Goal days", value: "\(week.filter(\.isGoalDay).count) of 7")
                    StatTile(title: "Streak", value: "\(model.streak) day\(model.streak == 1 ? "" : "s")")
                }
                NavigationLink(value: Route.share(.streak)) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.sipSecondary)
                NavigationLink("Next", value: Route.year).buttonStyle(.sipPrimary)
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Weekly recap")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.07")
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
                    HStack(alignment: .firstTextBaseline, spacing: SipSpace.m) {
                        Text(clock(nudge.minuteOfDay)).font(SipFont.row.monospacedDigit()).lineLimit(1).fixedSize().frame(minWidth: 92, alignment: .leading)
                            .foregroundStyle(nudge.minuteOfDay < model.minuteOfDay ? SipColor.textSecondary : SipColor.textPrimary)
                        VStack(alignment: .leading) {
                            Text(nudge.reason.isEmpty ? "Steady sip" : nudge.reason).font(SipFont.headline)
                            Text(nudge.held ? "No nudge, it waits quietly" : model.fmt(nudge.suggestedML))
                                .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Nudges planned around your day, workouts and the weather")
            }
            Section {
                Text("Quiet after \(clock(model.profile.reminders.quietFromMinutes)) for better sleep")
                Toggle("Quiet during meetings and Focus", isOn: Binding(get: { model.profile.reminders.quietInMeetings },
                                                                         set: { v in model.updateProfile { $0.reminders.quietInMeetings = v } }))
                Toggle("Adapt to heat and workouts", isOn: Binding(get: { model.profile.reminders.adaptToHeat },
                                                                    set: { v in model.updateProfile { $0.reminders.adaptToHeat = v } }))
            } footer: {
                Text("Meetings are held quietly when Focus is on. Sip does not read your calendar.")
            }
        }
        .navigationTitle("Rhythm")
        .accessibilityIdentifier("screen.20")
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
                    if let f = model.forecast {
                        Text("Your need, hour by hour").font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
                        HStack(alignment: .firstTextBaseline) {
                            Text(model.fmt(f.goalML)).font(SipFont.largeTitle)
                            if f.deltaML != 0 {
                                Text("\(f.deltaML > 0 ? "+" : "−")\(abs(f.deltaML)) today").font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                            }
                        }
                        Chart(f.hourlyML, id: \.hour) { h in
                            AreaMark(x: .value("Hour", h.hour), y: .value("ml", h.ml))
                                .foregroundStyle(SipColor.accentWater.opacity(0.4)).interpolationMethod(.catmullRom)
                            LineMark(x: .value("Hour", h.hour), y: .value("ml", h.ml))
                                .foregroundStyle(SipColor.action).interpolationMethod(.catmullRom)
                            if h.hour == model.minuteOfDay / 60 {
                                RuleMark(x: .value("Now", h.hour)).foregroundStyle(SipColor.textSecondary)
                                    .annotation(position: .top) { Text("Now").font(SipFont.caption) }
                            }
                        }
                        .chartXAxis {
                            AxisMarks(values: [7, 12, 17, 22]) { v in
                                AxisValueLabel { Text(v.as(Int.self).map { clock($0 * 60) } ?? "") }
                            }
                        }
                        .frame(height: 180)
                        .accessibilityLabel("Hourly need peaking at \(clock(f.peakHour * 60))")
                        SectionHeader(title: "What shaped it")
                        ForEach(f.rows) { row in
                            SipRow(symbol: "circle.fill", title: row.title, subtitle: row.detail) {
                                if let d = row.deltaML { Text("+\(model.fmt(d))").font(SipFont.footnote) }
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
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                .padding(SipSpace.margin)
            }
            .navigationTitle("Thirst forecast")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .accessibilityIdentifier("screen.21")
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

struct YearInWaterView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let y = year
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("SIP \(String(y.year))").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                Text("This year you drank").font(SipFont.title)
                Text("\(y.totalML / 1_000)").scaledFont(88, weight: .bold, design: .rounded)
                Text("litres of water.").font(SipFont.title)
                Text(y.bathtubs >= 1 ? "That's about \(bathtubWords(y.bathtubs)), filled one sip at a time."
                                     : "That's \(Int(y.bathtubs * 100))% of a bathtub, filled one sip at a time.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                HStack(spacing: SipSpace.m) {
                    StatTile(title: "Best month", value: y.bestMonth.map { Calendar.current.monthSymbols[$0.month - 1] } ?? "–")
                    StatTile(title: "Longest streak", value: "\(y.longestStreak) day\(y.longestStreak == 1 ? "" : "s")")
                }
                NavigationLink(value: Route.share(.year)) { Label("Share your year", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.sipPrimary)
                NavigationLink("Your year in the reef", value: Route.yearReef).buttonStyle(.sipSecondary)
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Your year")
        .navigationBarTitleDisplayMode(.inline)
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

struct YearInReefView: View {
    @Environment(AppModel.self) private var model
    @State private var month = 1
    /// Its own world: the replay shows the fish of the chosen month, not today's (TU3.06).
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some View {
        let y = YearReplay.year(Int(model.todayKey.prefix(4)) ?? 2026, history: model.history, entries: model.entries, pearlKeys: Set(model.pearlKeys))
        let upTo = y.months.prefix(month)
        let goalDays = upTo.reduce(0) { $0 + $1.goalDays }
        VStack(alignment: .leading, spacing: SipSpace.l) {
            Text("YOUR YEAR IN THE REEF").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
            Text("From one shell to a lagoon").font(SipFont.largeTitle)
            SceneView(camera: .garden, lighting: model.profile.reefTheme.sceneLighting, corals: min(goalDays / 5, 8))
                .environment(world)
                .frame(height: 260).clipShape(.rect(cornerRadius: SipRadius.bigCard))
                .onChange(of: upTo.last?.fish ?? 0, initial: true) { _, fish in
                    // Art is drawn at reef size, so a 260 pt frame holds six fish at most.
                    world.sync(fishCount: min(fish, 6), foundIDs: model.reef.foundIDs)
                }
                .accessibilityElement()
                .accessibilityLabel("Reef in \(Calendar.current.monthSymbols[month - 1])")
            Text(Calendar.current.monthSymbols[month - 1]).font(SipFont.headline)
            Slider(value: Binding(get: { Double(month) }, set: { month = Int($0.rounded()) }), in: 1...12, step: 1) { Text("Month") }
                .accessibilityValue(Calendar.current.monthSymbols[month - 1])
            HStack(spacing: SipSpace.m) {
                StatTile(title: "goal days", value: "\(goalDays)")
                StatTile(title: "fish", value: "\(upTo.reduce(0) { $0 + $1.fish })")
                StatTile(title: "pearls", value: "\(upTo.reduce(0) { $0 + $1.pearls })")
            }
            Spacer()
        }
        .padding(SipSpace.margin)
        .navigationTitle("Year in the reef")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { month = Int(model.todayKey.dropFirst(5).prefix(2)) ?? 12 }
        .accessibilityIdentifier("screen.62")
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
            .padding(SipSpace.margin)
        }
        .navigationTitle("Share your \(initial.title.lowercased())")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.34")
    }

    private var rendered: Image? {
        let renderer = ImageRenderer(content: card.frame(width: 300, height: 400).environment(model))
        renderer.scale = displayScale
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    private var card: some View {
        let s = Self.styles[style]
        let name = model.profile.displayName
        return ZStack {
            LinearGradient(colors: s.bg.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)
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
