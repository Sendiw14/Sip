import SipCore
import SwiftUI

/// 10 You: profile, Plus card, plan rows, Smart Sources and data controls.
struct YouView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @State private var editingName = false
    @State private var nameDraft = ""
    /// Held at one time: the banner is a still, not a running scene (TU5.02).
    @State private var bannerWorld = ReefWorld(fixedTime: 4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: SipSpace.m) {
                    banner
                    VStack(spacing: SipSpace.m) {
                        stats
                        if !model.hasPlus { PlusCard() }
                        ListCard(fill: SipColor.cardSoft) {
                            row(.goalBody, "target", SipColor.action, "Daily goal", model.fmt(model.goalML))
                            Divider().padding(.leading, 48)
                            row(.reminders, "bell.fill", SipColor.action, "Reminders",
                                model.profile.reminders.enabled ? model.profile.reminders.style.displayName : "Off")
                            Divider().padding(.leading, 48)
                            row(.duo, "person.2.fill", SipColor.action, "Duo",
                                model.duo.partners.first.map { "With \($0.snapshot.displayName)" } ?? "Invite")
                            Divider().padding(.leading, 48)
                            row(.rhythm, "waveform.path.ecg", SipColor.action, "Your rhythm", nil)
                            Divider().padding(.leading, 48)
                            Button { model.open(.forecast) } label: {
                                rowLabel("sun.max.fill", SipColor.action, "Thirst forecast", model.hasPlus ? nil : "Plus")
                            }
                            .buttonStyle(.plain)
                        }
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("Smart sources").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                                .padding(.leading, 4)
                            ListCard(fill: SipColor.cardSoft) {
                                Toggle(isOn: Binding(get: { model.profile.healthWrite }, set: { on in
                                    if on { model.moment = .connectHealth } else { model.updateProfile { $0.healthWrite = false } }
                                })) { SipRow(symbol: "heart.fill", tint: SipColor.danger, title: "Apple Health") }
                                Divider().padding(.leading, 48)
                                Toggle(isOn: Binding(get: { model.profile.weatherOn }, set: { on in
                                    Task {
                                        if on { await model.weather.requestPermission() }
                                        model.updateProfile { $0.weatherOn = on }
                                        await model.weather.refresh(enabled: on)
                                    }
                                })) { SipRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Local weather") }
                                Divider().padding(.leading, 48)
                                Toggle(isOn: Binding(get: { model.profile.sleepOn }, set: { on in
                                    model.updateProfile { $0.sleepOn = on }
                                    if on { Task { _ = await model.health.requestAuthorization(sleep: true) } }
                                })) { SipRow(symbol: "bed.double.fill", tint: SipColor.link, title: "Sleep", subtitle: "Off by default") }
                            }
                            .tint(SipColor.action)
                            Text("Sources only adjust your goal and nudges. Weather: \(weatherStatus).")
                                .sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                                .padding(.horizontal, 4)
                        }
                        ListCard(fill: SipColor.cardSoft) {
                            row(.settings, "gearshape.fill", SipColor.action, "Settings", nil)
                            Divider().padding(.leading, 48)
                            row(.privacy, "lock.fill", SipColor.action, "Privacy and data", nil)
                            Divider().padding(.leading, 48)
                            row(.goalExplainer, "questionmark.circle.fill", SipColor.action, "How your goal works", nil)
                            Divider().padding(.leading, 48)
                            row(.drinkFactors, "cup.and.saucer.fill", SipColor.action, "How drinks count", nil)
                        }
                    }
                    .padding(.horizontal, SipSpace.margin)
                }
                .padding(.bottom, 100)
            }
            .ignoresSafeArea(edges: .top)
            .background(SipColor.surface)
            .toolbar(.hidden, for: .navigationBar)
            .sipRoutes()
            .alert("Your name", isPresented: $editingName) {
                TextField("Name", text: $nameDraft)
                Button("Save") { model.updateProfile { $0.displayName = nameDraft.trimmingCharacters(in: .whitespaces) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Shown here, and to your duo only if you share it.")
            }
        }
        .accessibilityIdentifier("screen.10")
    }

    /// S0701: the reef as one held frame (no live scene here), the avatar and the since line in white.
    private var banner: some View {
        let name = model.profile.displayName
        return ZStack(alignment: .bottomLeading) {
            SceneView(camera: .dive(0.9), lighting: model.profile.reefTheme.sceneLighting, corals: min(model.reef.corals, 4))
                .environment(bannerWorld)
                .onAppear { bannerWorld.sync(fishCount: min(2, model.reef.foundIDs.count), foundIDs: model.reef.foundIDs) }
                .accessibilityHidden(true)
            LinearGradient(colors: [.clear, Color(hex: 0x0B2A6B).opacity(0.8)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)
                .accessibilityHidden(true)
            Button {
                nameDraft = name
                editingName = true
            } label: {
                HStack(spacing: SipSpace.m) {
                    if !typeSize.isAccessibilitySize {
                        Text(name.first.map { String($0).uppercased() } ?? "S")
                            .sipText(.statValue).foregroundStyle(SipColor.action)
                            .frame(width: 68, height: 68)
                            .background(.white, in: .circle)
                            .overlay(Circle().stroke(SipColor.surfaceAqua.opacity(0.35), lineWidth: 4).padding(-4))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name.isEmpty ? "Add your name" : name).sipText(.pageTitle)
                        Text(sinceLine).sipText(.footnote)
                    }
                    .foregroundStyle(.white)
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Double tap to edit your name")
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 32)
        }
        .frame(height: 250)
        .clipped()
    }

    private var stats: some View {
        // At accessibility sizes three cards in a row break words letter by letter, so they stack (TU7.03).
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.s)) : AnyLayout(HStackLayout(spacing: SipSpace.s))
        return layout {
            stat("flame.fill", SipColor.warmth, "\(model.streak)", "day streak")
            stat("fish.fill", SipColor.action, "\(model.reef.foundIDs.count) of \(ReefCatalog.species.count)", "species")
            stat("circle.fill", SipColor.violet.opacity(0.45), "\(model.pearlKeys.count)", "pearls")
        }
    }

    private func stat(_ symbol: String, _ tint: Color, _ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            HStack(spacing: 4) {
                Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
                Text(value).sipText(.quickAdd).foregroundStyle(SipColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            }
            Text(label).sipText(.caption).foregroundStyle(SipColor.textSecondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SipColor.cardSoft, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private func row(_ route: Route, _ symbol: String, _ tint: Color, _ title: String, _ value: String?) -> some View {
        NavigationLink(value: route) { rowLabel(symbol, tint, title, value) }.buttonStyle(.plain)
    }

    private func rowLabel(_ symbol: String, _ tint: Color, _ title: String, _ value: String?) -> some View {
        SipRow(symbol: symbol, tint: tint, title: title) {
            HStack(spacing: 6) {
                if let value { Text(value).sipText(.footnote).foregroundStyle(SipColor.textSecondary) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(SipColor.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 54)
        .contentShape(.rect)
    }

    private var weatherStatus: String {
        guard model.profile.weatherOn else { return "off" }
        return switch model.weather.status {
        case .off: "off"
        case .needsPermission: "needs location"
        case .denied: "location is off for Sip, so your climate setting applies"
        case .loading: "loading"
        case .ready: "on"
        case .unavailable(let why): "\(why.lowercased()), so your climate setting applies"
        }
    }

    private var sinceLine: String {
        guard let first = model.entries.first?.loggedAt else { return "Your first glass is waiting" }
        return "Sipping since \(first.formatted(.dateTime.month(.wide))) · \(model.fmtLong(model.totalCountedML))"
    }
}

private struct PlusCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("Sip Plus").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
            Text("Thirst forecast, Run mode, reef themes, widgets and Watch.").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
            Button(model.store.introEligible ? "Try free" : "See Plus") { model.moment = .paywall }
                .buttonStyle(.sipPrimary)
        }
        .padding(SipSpace.l)
        .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
    }
}

/// 52 Goal and body: the goal number leads, the inputs sit below it and change it as they change (S0703).
struct GoalBodyView: View {
    @Environment(AppModel.self) private var model
    @State private var settingOwn = false

    var body: some View {
        let profile = model.profile
        Form {
            ListTitle("Goal and body")
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Units.number(model.goalML, model.unit)).sipText(SipTextStyle(size: 52, weight: .heavy, relativeTo: .largeTitle)).monospacedDigit()
                        .foregroundStyle(SipColor.textPrimary)
                        .contentTransition(.numericText(value: Double(model.goalML)))
                        .minimumScaleFactor(0.5).lineLimit(1)
                    Text("\(Units.suffix(model.unit)) a day, \(profile.customGoalML == nil ? "from you and your day" : "set by you")")
                        .font(.settingDetail).foregroundStyle(SipColor.textSecondary)
                }
                .animation(SipMotion.tap, value: model.goalML)
                .accessibilityElement(children: .combine)
                .listRowInsets(EdgeInsets(top: SipSpace.l, leading: SipSpace.l, bottom: SipSpace.l, trailing: SipSpace.l))
            }
            Section(plain: "You") {
                HStack(spacing: SipSpace.s) {
                    SettingLabel(title: "Weight")
                    Spacer(minLength: SipSpace.s)
                    SettingValue("\(Int(profile.weightKg)) kg")
                    CompactStepper(label: "Weight", value: Binding(get: { Int(profile.weightKg) }, set: { v in model.updateProfile { $0.weightKg = Double(v) } }),
                                   range: 30...200, spoken: { "\($0) kilograms" })
                }
                .settingRow(vertical: 2)
                Group {
                    SettingPicker(title: "Activity", value: profile.activity.displayName,
                                  selection: Binding(get: { profile.activity }, set: { a in model.updateProfile { $0.activity = a } })) {
                        ForEach(Activity.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    SettingPicker(title: "Where you live", value: profile.climate.displayName,
                                  selection: Binding(get: { profile.climate }, set: { c in model.updateProfile { $0.climate = c } })) {
                        ForEach(Climate.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                }
                .settingRow()
            }
            Section {
                Group {
                    NavigationLink(value: Route.goalExplainer) { SettingLabel(title: "How your goal works") }
                    // The draggable ring that sets your own goal moved into a sheet opened from this row (D-100).
                    Button { settingOwn = true } label: {
                        HStack {
                            SettingLabel(title: "Set my own goal")
                            Spacer(minLength: SipSpace.s)
                            if let custom = profile.customGoalML { SettingValue(model.fmt(custom)) }
                            SettingChevron()
                        }
                        .rowTapArea()
                    }
                    .buttonStyle(.plain)
                }
                .settingRow()
            } footer: {
                ListNote("General guidance, not medical advice.")
            }
        }
        .navigationTitle("Goal and body")
        .plainList(titleInPage: true)
        .settingList()
        .sheet(isPresented: $settingOwn) { OwnGoalSheet() }
        .accessibilityIdentifier("screen.52")
    }
}

/// Set my own goal: drag the ring (or adjust it with VoiceOver), then save; or go back to the computed goal.
private struct OwnGoalSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Int?

    var body: some View {
        let custom = model.profile.customGoalML
        let shown = draft ?? model.goalML
        let floor = SipConfig.goalFloorML.value, ceiling = SipConfig.goalCeilingML.value
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.xl) {
                Text("Set my own goal").sipText(.sheetTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                GeometryReader { geo in
                    let side = min(geo.size.width, 260)
                    ZStack {
                        ProgressRing(progress: Double(shown - floor) / Double(ceiling - floor), lineWidth: 18)
                        VStack(spacing: SipSpace.xs) {
                            BigNumber(value: shown, unit: model.unit).foregroundStyle(SipColor.textPrimary)
                            Text(custom == nil && draft == nil ? "a day, from you and your day" : "a day, set by you")
                                .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                        }
                        .padding(30)
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                    .contentShape(.circle)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        let c = CGPoint(x: geo.size.width / 2, y: side / 2)
                        var angle = atan2(value.location.x - c.x, c.y - value.location.y)
                        if angle < 0 { angle += 2 * .pi }
                        draft = GoalEngine.round50(floor + Int(Double(ceiling - floor) * angle / (2 * .pi)))
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Daily goal")
                    .accessibilityValue("\(shown) millilitres")
                    .accessibilityAdjustableAction { direction in
                        let base = draft ?? model.goalML
                        draft = min(max(base + (direction == .increment ? 50 : -50), floor), ceiling)
                    }
                }
                .frame(height: 260)
                if let draft, draft != model.goalML {
                    Button("Save goal") {
                        model.updateProfile { $0.customGoalML = draft }
                        dismiss()
                    }
                    .buttonStyle(.sipPrimary)
                }
                if custom != nil {
                    Button("Use the computed goal") { model.updateProfile { $0.customGoalML = nil }; dismiss() }
                        .buttonStyle(.sipSecondary)
                }
                Button("Cancel") { dismiss() }.font(.settingTitle).frame(maxWidth: .infinity).minTapTarget()
                GuidanceNote()
            }
            .padding(SipSpace.xl)
        }
        .presentationDetents([.large])
        .presentationBackground(SipColor.surface)
    }
}

/// 70 How your goal works: the GoalEngine breakdown, never hidden adjustments.
struct GoalExplainerView: View {
    @Environment(AppModel.self) private var model
    @State private var doctorDraft = 2_000

    var body: some View {
        let doctor = model.profile.doctorLimitML
        List {
            ListTitle("How your goal works")
            Section {
                ForEach(model.goal.lines, id: \.self) { line in
                    let row = Self.row(line)
                    HStack(spacing: SipSpace.s) {
                        SettingLabel(title: row.title, subtitle: row.detail)
                        Spacer(minLength: SipSpace.s)
                        SettingValue(row.value)
                    }
                    .accessibilityElement(children: .combine)
                    .settingRow()
                }
            } header: {
                ListNote("Today: \(model.fmt(model.goalML))", header: true)
            } footer: {
                ListNote("General guidance, not medical advice.")
            }
            Section {
                SettingToggle("My doctor set my limit", isOn: Binding(
                    get: { doctor != nil },
                    set: { on in model.updateProfile { $0.doctorLimitML = on ? doctorDraft : nil } }
                ))
                .settingRow()
                if let doctor {
                    VolumeStepper(volume: Binding(get: { doctor }, set: { v in
                        doctorDraft = v
                        model.updateProfile { $0.doctorLimitML = v }
                    }), range: 500...6_000)
                }
            } footer: {
                ListNote("With a doctor's limit, Sip uses only your number and never adds extra.")
            }
            Section {
                NavigationLink(value: Route.goalBody) { SettingLabel(title: "Set my own goal") }.settingRow()
            }
        }
        .navigationTitle("How your goal works")
        .plainList(titleInPage: true)
        .settingList()
        .accessibilityIdentifier("screen.70")
    }

    /// One GoalEngine line as the pack's row: "Body, 63 kg x 35 ml = 2,205 ml" is Body, its working, and 2,205 ml.
    /// The engine's lines stay the one source, so the screen cannot show an adjustment the goal does not make.
    static func row(_ line: String) -> (title: String, detail: String?, value: String) {
        let rounded = " a day, rounded"
        if line.hasSuffix(rounded) { return ("Rounded", nil, String(line.dropLast(rounded.count))) }
        var title = line, value = "", detail: String?
        if let r = line.range(of: " = ") ?? line.range(of: ": ") {
            title = String(line[..<r.lowerBound])
            value = String(line[r.upperBound...])
        }
        if let r = title.range(of: ", ") {
            detail = String(title[r.upperBound...])
            title = String(title[..<r.lowerBound])
        }
        // "only on hot days, up to 400 ml": the condition goes under the title, the amount stays on the right.
        if detail == nil, let r = value.range(of: ", ") {
            let condition = value[..<r.lowerBound]
            detail = condition.prefix(1).uppercased() + condition.dropFirst()
            value = String(value[r.upperBound...])
        }
        return (title, detail, value)
    }
}

/// 71 How drinks count, with a worked example. Tap a drink to change its share.
struct DrinkFactorsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ListTitle("How drinks count")
            Section {
                ForEach(model.profile.presets.filter { p in DrinkPreset.defaults.contains { $0.id == p.id } }) { preset in
                    NavigationLink(value: Route.editPreset(preset.id)) {
                        HStack(spacing: SipSpace.s) {
                            SettingLabel(symbol: preset.kind.symbolName, tint: preset.kind.tileTint, title: preset.name)
                            Spacer(minLength: SipSpace.s)
                            SettingValue(preset.factorPercent == 0 ? "Not counted" : "\(preset.factorPercent)%")
                        }
                    }
                    .settingRow()
                }
            } header: {
                ListNote("Each drink counts by how much water it holds.")
            } footer: {
                ListNote("A simple rule of thumb, not a lab measurement.")
            }
            Section(plain: "Example") {
                let coffee = model.profile.presets.first { $0.kind == .coffee }?.factorPercent ?? 80
                Text("A 250 ml coffee counts as \(model.fmt(HydrationCatalog.counted(volumeML: 250, factorPercent: coffee))) of water at \(coffee)%.")
            }
        }
        .navigationTitle("How drinks count")
        .plainList(titleInPage: true)
        .accessibilityIdentifier("screen.71")
    }
}

/// 51 Reminders: style, preview, your day, staying quiet, and limits (76).
struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var denied = false

    var body: some View {
        let r = model.profile.reminders
        Form {
            Section {
                SettingToggle("Smart reminders", symbol: "bell.fill", isOn: Binding(get: { r.enabled }, set: { on in
                    Task {
                        var allowed = on
                        if on { allowed = await model.nudges.requestPermission() }
                        denied = on && !allowed
                        model.updateProfile { $0.reminders.enabled = allowed }
                        model.replanNudges()
                    }
                }))
                .settingRow()
                if denied || (r.enabled && model.notificationStatus == .denied) {
                    // G-03: denied permission never blocks; it shows the way back.
                    Button("Notifications are off for Sip. Open Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            } footer: {
                ListNote("Long-press any Sip reminder to log without opening the app.")
            }
            Section(plain: "Style") {
                Picker("Style", selection: Binding(get: { r.style }, set: { s in model.updateProfile { $0.reminders.style = s } })) {
                    ForEach(ReminderStyle.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                // The nudge preview: the notification's words, then its actions (D-65).
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    SettingLabel(symbol: "drop.fill", title: "Time for a sip",
                                 subtitle: "Today \(model.fmt(model.countedToday)) of \(model.fmt(model.goalML)). \(model.fmt(model.nextNudge?.suggestedML ?? 250)) keeps you on pace.")
                    let pills = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    pills {
                        Button("+250 ml") { model.log(.water, volumeML: 250, source: .notification) }
                        Button("+500 ml") { model.log(.water, volumeML: 500, source: .notification) }
                        Button("Snooze") { model.nudges.snooze() }
                    }
                    .buttonStyle(.bordered).font(.caption)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Preview")
                .settingRow()
            }
            Section(plain: "Your day") {
                TimeRow(title: "Wake", minutes: r.wakeMinutes) { m in model.updateProfile { $0.reminders.wakeMinutes = m; $0.reminders.quietUntilMinutes = m } }
                TimeRow(title: "Bedtime", minutes: r.bedtimeMinutes) { m in model.updateProfile { $0.reminders.bedtimeMinutes = m } }
            }
            Section(plain: "Stay quiet") {
                Group {
                    SettingToggle("Only when I am behind", isOn: bind(\.onlyWhenBehind))
                    NavigationLink(value: Route.nudgeLimits) {
                        HStack {
                            SettingLabel(title: "Nudge limits")
                            Spacer(minLength: SipSpace.s)
                            SettingValue("\(r.maxPerDay) a day")
                        }
                    }
                    // Kept switches the pack does not draw (D-101), after the rows it does.
                    SettingToggle("After my goal is done", isOn: bind(\.quietAfterGoal))
                    SettingToggle("Streak reminder in the evening", isOn: bind(\.streakRiskOn))
                    SettingToggle("Weekly recap on Monday", isOn: bind(\.recapOn))
                }
                .settingRow()
            }
            Section {
                Text("Sound: Droplet · Haptic: soft tap").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            }
        }
        .navigationTitle("Reminders")
        .plainList()
        .settingList()
        .onChange(of: model.profile.reminders) { model.replanNudges() }
        .accessibilityIdentifier("screen.51")
    }

    private func bind(_ key: WritableKeyPath<ReminderSettings, Bool>) -> Binding<Bool> {
        Binding(get: { model.profile.reminders[keyPath: key] }, set: { v in model.updateProfile { $0.reminders[keyPath: key] = v } })
    }
}

/// A time-of-day row bound to minutes after midnight: the pack's plain grey time, which opens a wheel to change it.
struct TimeRow: View {
    @Environment(AppModel.self) private var model
    let title: String
    let minutes: Int
    let set: (Int) -> Void
    @State private var open = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        var calendar = Calendar.current
        calendar.timeZone = model.timeZone
        let base = calendar.startOfDay(for: model.now)
        let date = base.addingTimeInterval(Double(minutes) * 60)
        // Beside its title the time breaks inside "AM" at accessibility sizes.
        let stacked = typeSize.isAccessibilitySize
        let row = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        return VStack(spacing: 0) {
            Button { withAnimation(SipMotion.tap) { open.toggle() } } label: {
                row {
                    SettingLabel(title: title)
                    if !stacked { Spacer(minLength: SipSpace.s) }
                    Text(date.formatted(date: .omitted, time: .shortened)).font(.settingValue)
                        .foregroundStyle(open ? SipColor.link : SipColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .rowTapArea()
            }
            .buttonStyle(.plain)
            .accessibilityHint(open ? "Double tap to close the time picker" : "Double tap to change")
            if open {
                DatePicker(title, selection: Binding(
                    get: { date },
                    set: { date in
                        let p = calendar.dateComponents([.hour, .minute], from: date)
                        set((p.hour ?? 0) * 60 + (p.minute ?? 0))
                    }), displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
            }
        }
        .settingRow()
    }
}

/// 76 Nudge limits: caps, quiet hours, gap, live status and "Stop for today".
struct NudgeLimitsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let r = model.profile.reminders
        Form {
            Section {
                Group {
                    Text("Today: \(model.nudgesSentToday) of \(r.maxPerDay) nudges sent").font(.settingTitle).foregroundStyle(SipColor.textPrimary)
                    Button { model.pauseNudgesToday(!model.nudgesPaused) } label: {
                        Text(model.nudgesPaused ? "Resume nudges today" : "Stop for today").font(.settingTitle).foregroundStyle(SipColor.link)
                    }
                }
                .settingRow()
            } footer: {
                ListNote("Stop for today lasts until tomorrow morning. Siri and Control Center can do it too.")
            }
            Section(plain: "Limits") {
                HStack {
                    SettingLabel(title: "At most \(r.maxPerDay) a day")
                    Spacer(minLength: SipSpace.s)
                    CompactStepper(label: "Nudges a day", value: Binding(get: { r.maxPerDay }, set: { v in model.updateProfile { $0.reminders.maxPerDay = v } }),
                                   range: 1...10, spoken: { "At most \($0) a day" })
                }
                .settingRow(vertical: 2)
                HStack {
                    SettingLabel(title: "At least \(r.minGapMinutes) min apart")
                    Spacer(minLength: SipSpace.s)
                    CompactStepper(label: "Time between nudges", value: Binding(get: { r.minGapMinutes }, set: { v in model.updateProfile { $0.reminders.minGapMinutes = v } }),
                                   range: 30...240, step: 15, spoken: { "At least \($0) minutes apart" })
                }
                .settingRow(vertical: 2)
                SettingToggle("Only when I am behind", isOn: Binding(get: { r.onlyWhenBehind }, set: { v in model.updateProfile { $0.reminders.onlyWhenBehind = v } }))
                    .settingRow()
            }
            Section(plain: "Quiet hours") {
                TimeRow(title: "Quiet from", minutes: r.quietFromMinutes) { m in model.updateProfile { $0.reminders.quietFromMinutes = m } }
                TimeRow(title: "Quiet until", minutes: r.quietUntilMinutes) { m in model.updateProfile { $0.reminders.quietUntilMinutes = m } }
            }
        }
        .navigationTitle("Nudge limits")
        .plainList()
        .settingList()
        .onChange(of: model.profile.reminders) { model.replanNudges() }
        .task { model.nudgesSentToday = await model.nudges.deliveredToday(now: model.now, timeZone: model.timeZone) }
        .accessibilityIdentifier("screen.76")
    }
}
