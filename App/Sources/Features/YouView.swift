import SipCore
import SwiftUI

/// 10 You: profile, Plus card, plan rows, Smart Sources and data controls.
struct YouView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @State private var editingName = false
    @State private var nameDraft = ""

    var body: some View {
        NavigationStack {
            List {
                Section { header }
                if !model.hasPlus {
                    Section { PlusCard() }
                }
                Section("Your plan") {
                    NavigationLink(value: Route.goalBody) {
                        SipRow(symbol: "target", title: "Daily goal", subtitle: model.fmt(model.goalML)) { EmptyView() }
                    }
                    NavigationLink(value: Route.reminders) {
                        SipRow(symbol: "bell.fill", tint: SipColor.link, title: "Reminders",
                               subtitle: model.profile.reminders.enabled ? "\(model.profile.reminders.style.displayName) · wake \(clock(model.profile.reminders.wakeMinutes))" : "Off") { EmptyView() }
                    }
                    NavigationLink(value: Route.duo) {
                        SipRow(symbol: "person.2.fill", tint: SipColor.success, title: "Duo",
                               subtitle: model.duo.partners.first.map { "With \($0.snapshot.displayName)" } ?? "Hydrate with someone") { EmptyView() }
                    }
                    NavigationLink(value: Route.rhythm) {
                        SipRow(symbol: "waveform.path.ecg", tint: SipColor.warmth, title: "Your rhythm") { EmptyView() }
                    }
                    Button { model.open(.forecast) } label: {
                        SipRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Thirst forecast", subtitle: model.hasPlus ? nil : "Sip Plus") { EmptyView() }
                    }
                    .buttonStyle(.plain)
                }
                Section {
                    Toggle(isOn: Binding(get: { model.profile.healthWrite }, set: { on in
                        if on { model.moment = .connectHealth } else { model.updateProfile { $0.healthWrite = false } }
                    })) { SipRow(symbol: "heart.fill", tint: SipColor.danger, title: "Apple Health") }
                    Toggle(isOn: Binding(get: { model.profile.weatherOn }, set: { on in
                        Task {
                            if on { await model.weather.requestPermission() }
                            model.updateProfile { $0.weatherOn = on }
                            await model.weather.refresh(enabled: on)
                        }
                    })) { SipRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Local weather") }
                    Toggle(isOn: Binding(get: { model.profile.sleepOn }, set: { on in
                        model.updateProfile { $0.sleepOn = on }
                        if on { Task { _ = await model.health.requestAuthorization(sleep: true) } }
                    })) { SipRow(symbol: "bed.double.fill", tint: SipColor.link, title: "Sleep", subtitle: "Off by default") }
                } header: {
                    Text("Smart sources")
                } footer: {
                    Text("Sources only adjust your goal and nudges. Weather: \(weatherStatus).")
                }
                Section {
                    NavigationLink(value: Route.settings) { SipRow(symbol: "gearshape.fill", tint: SipColor.textSecondary, title: "All settings") }
                    NavigationLink(value: Route.privacy) { SipRow(symbol: "lock.fill", tint: SipColor.textSecondary, title: "Privacy and data") }
                    NavigationLink(value: Route.goalExplainer) { SipRow(symbol: "questionmark.circle.fill", title: "How your goal works") }
                    NavigationLink(value: Route.drinkFactors) { SipRow(symbol: "cup.and.saucer.fill", tint: SipColor.warmth, title: "How drinks count") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(SipColor.surface)
            .navigationTitle("You")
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

    private var header: some View {
        let name = model.profile.displayName
        return Button {
            nameDraft = name
            editingName = true
        } label: {
            HStack(spacing: SipSpace.m) {
                if !typeSize.isAccessibilitySize {
                    Text(name.first.map { String($0).uppercased() } ?? "S")
                        .font(SipFont.title).foregroundStyle(.white)
                        .frame(width: 56, height: 56).background(SipColor.action, in: .circle)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.isEmpty ? "Add your name" : name).font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                    Text(sinceLine).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                Spacer()
                Image(systemName: "pencil").foregroundStyle(SipColor.textSecondary).accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Double tap to edit your name")
    }

    private var sinceLine: String {
        guard let first = model.entries.first?.loggedAt else { return "Your first glass is waiting" }
        return "Sipping since \(first.formatted(.dateTime.month(.wide))) · \(model.fmtLong(model.totalCountedML)) so far"
    }
}

private struct PlusCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Text("Sip Plus").font(SipFont.headline)
            Text("Thirst forecast, Run mode, reef themes, widgets and Watch.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            Button(model.store.introEligible ? "Try free" : "See Plus") { model.moment = .paywall }
                .buttonStyle(.sipPrimary)
        }
        .padding(.vertical, SipSpace.s)
    }
}

/// 52 Goal and body: a draggable ring sets a custom goal; inputs explain the computed one.
struct GoalBodyView: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Int?

    var body: some View {
        let custom = model.profile.customGoalML
        let shown = draft ?? model.goalML
        let floor = SipConfig.goalFloorML.value, ceiling = SipConfig.goalCeilingML.value
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.xl) {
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
                        self.draft = nil
                    }
                    .buttonStyle(.sipPrimary)
                }
                if custom != nil {
                    Button("Use the computed goal") { model.updateProfile { $0.customGoalML = nil }; draft = nil }
                        .buttonStyle(.sipSecondary)
                }
                GoalInputsForm()
                NavigationLink("How your goal works", value: Route.goalExplainer).font(.headline)
                GuidanceNote()
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
        .background(SipColor.surface)
        .navigationTitle("Goal and body")
        .accessibilityIdentifier("screen.52")
    }
}

/// 70 How your goal works: the GoalEngine breakdown, never hidden adjustments.
struct GoalExplainerView: View {
    @Environment(AppModel.self) private var model
    @State private var doctorDraft = 2_000

    var body: some View {
        let doctor = model.profile.doctorLimitML
        List {
            Section {
                ForEach(model.goal.lines, id: \.self) { Text($0).font(SipFont.row) }
            } header: {
                Text("Today: \(model.fmt(model.goalML))")
            } footer: {
                Text("General guidance, not medical advice.")
            }
            Section {
                Toggle("My doctor set my limit", isOn: Binding(
                    get: { doctor != nil },
                    set: { on in model.updateProfile { $0.doctorLimitML = on ? doctorDraft : nil } }
                ))
                if let doctor {
                    VolumeStepper(volume: Binding(get: { doctor }, set: { v in
                        doctorDraft = v
                        model.updateProfile { $0.doctorLimitML = v }
                    }), range: 500...6_000)
                }
            } footer: {
                Text("With a doctor's limit, Sip uses only your number and never adds extra.")
            }
            Section {
                NavigationLink("Set my own goal", value: Route.goalBody)
            }
        }
        .navigationTitle("How your goal works")
        .accessibilityIdentifier("screen.70")
    }
}

/// 71 How drinks count, with a worked example. Tap a drink to change its share.
struct DrinkFactorsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                ForEach(model.profile.presets.filter { p in DrinkPreset.defaults.contains { $0.id == p.id } }) { preset in
                    NavigationLink(value: Route.editPreset(preset.id)) {
                        SipRow(symbol: preset.kind.symbolName, title: preset.name) {
                            Text(preset.factorPercent == 0 ? "Not counted" : "\(preset.factorPercent)%")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(SipColor.textPrimary)
                        }
                    }
                }
            } footer: {
                Text("A simple rule of thumb, not a lab measurement.")
            }
            Section("Example") {
                let coffee = model.profile.presets.first { $0.kind == .coffee }?.factorPercent ?? 80
                Text("A 250 ml coffee counts as \(model.fmt(HydrationCatalog.counted(volumeML: 250, factorPercent: coffee))) of water at \(coffee)%.")
            }
        }
        .navigationTitle("How drinks count")
        .accessibilityIdentifier("screen.71")
    }
}

/// 51 Reminders: style, preview, your day, staying quiet, and limits (76).
struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @State private var denied = false

    var body: some View {
        let r = model.profile.reminders
        Form {
            Section {
                Toggle("Smart reminders", isOn: Binding(get: { r.enabled }, set: { on in
                    Task {
                        var allowed = on
                        if on { allowed = await model.nudges.requestPermission() }
                        denied = on && !allowed
                        model.updateProfile { $0.reminders.enabled = allowed }
                        model.replanNudges()
                    }
                }))
                if denied || (r.enabled && model.notificationStatus == .denied) {
                    // G-03: denied permission never blocks; it shows the way back.
                    Button("Notifications are off for Sip. Open Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            } footer: {
                Text("Long-press any Sip reminder to log without opening the app.")
            }
            Section("Style") {
                Picker("Style", selection: Binding(get: { r.style }, set: { s in model.updateProfile { $0.reminders.style = s } })) {
                    ForEach(ReminderStyle.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("Preview").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    Text("Time for a sip").font(SipFont.headline)
                    Text("Today \(model.fmt(model.countedToday)) of \(model.fmt(model.goalML)). \(model.fmt(model.nextNudge?.suggestedML ?? 250)) keeps you on pace.")
                        .font(SipFont.footnote)
                    HStack {
                        Button("+ 250 ml") { model.log(.water, volumeML: 250, source: .notification) }
                        Button("+ 500 ml") { model.log(.water, volumeML: 500, source: .notification) }
                        Button("Snooze") { model.nudges.snooze() }
                    }
                    .buttonStyle(.bordered).font(.caption)
                }
                .padding(SipSpace.s)
            }
            Section("Your day") {
                TimeRow(title: "Wake", minutes: r.wakeMinutes) { m in model.updateProfile { $0.reminders.wakeMinutes = m; $0.reminders.quietUntilMinutes = m } }
                TimeRow(title: "Bedtime", minutes: r.bedtimeMinutes) { m in model.updateProfile { $0.reminders.bedtimeMinutes = m } }
            }
            Section("Stay quiet") {
                Toggle("After my goal is done", isOn: bind(\.quietAfterGoal))
                Toggle("Only when I am behind", isOn: bind(\.onlyWhenBehind))
                Toggle("Streak reminder in the evening", isOn: bind(\.streakRiskOn))
                Toggle("Weekly recap on Monday", isOn: bind(\.recapOn))
                NavigationLink("Nudge limits", value: Route.nudgeLimits)
            }
            Section {
                Text("Sound: Droplet · Haptic: soft tap").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            }
        }
        .navigationTitle("Reminders")
        .onChange(of: model.profile.reminders) { model.replanNudges() }
        .accessibilityIdentifier("screen.51")
    }

    private func bind(_ key: WritableKeyPath<ReminderSettings, Bool>) -> Binding<Bool> {
        Binding(get: { model.profile.reminders[keyPath: key] }, set: { v in model.updateProfile { $0.reminders[keyPath: key] = v } })
    }
}

/// A time-of-day picker bound to minutes after midnight.
struct TimeRow: View {
    @Environment(AppModel.self) private var model
    let title: String
    let minutes: Int
    let set: (Int) -> Void

    var body: some View {
        var calendar = Calendar.current
        calendar.timeZone = model.timeZone
        let base = calendar.startOfDay(for: model.now)
        return DatePicker(title, selection: Binding(
            get: { base.addingTimeInterval(Double(minutes) * 60) },
            set: { date in
                let p = calendar.dateComponents([.hour, .minute], from: date)
                set((p.hour ?? 0) * 60 + (p.minute ?? 0))
            }), displayedComponents: .hourAndMinute)
    }
}

/// 76 Nudge limits: caps, quiet hours, gap, live status and "Stop for today".
struct NudgeLimitsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let r = model.profile.reminders
        Form {
            Section {
                Text("Today: \(model.nudgesSentToday) of \(r.maxPerDay) nudges sent").font(SipFont.headline)
                Button(model.nudgesPaused ? "Resume nudges today" : "Stop for today") { model.pauseNudgesToday(!model.nudgesPaused) }
            } footer: {
                Text("Stop for today lasts until tomorrow morning. Siri and Control Center can do it too.")
            }
            Section("Limits") {
                Stepper("At most \(r.maxPerDay) a day", value: Binding(get: { r.maxPerDay }, set: { v in model.updateProfile { $0.reminders.maxPerDay = v } }), in: 1...10)
                Stepper("At least \(r.minGapMinutes) min apart", value: Binding(get: { r.minGapMinutes }, set: { v in model.updateProfile { $0.reminders.minGapMinutes = v } }), in: 30...240, step: 15)
                Toggle("Only when I am behind", isOn: Binding(get: { r.onlyWhenBehind }, set: { v in model.updateProfile { $0.reminders.onlyWhenBehind = v } }))
            }
            Section("Quiet hours") {
                TimeRow(title: "Quiet from", minutes: r.quietFromMinutes) { m in model.updateProfile { $0.reminders.quietFromMinutes = m } }
                TimeRow(title: "Quiet until", minutes: r.quietUntilMinutes) { m in model.updateProfile { $0.reminders.quietUntilMinutes = m } }
            }
        }
        .navigationTitle("Nudge limits")
        .onChange(of: model.profile.reminders) { model.replanNudges() }
        .task { model.nudgesSentToday = await model.nudges.deliveredToday(now: model.now, timeZone: model.timeZone) }
        .accessibilityIdentifier("screen.76")
    }
}
