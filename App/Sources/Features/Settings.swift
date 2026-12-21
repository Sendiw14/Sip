import AppIntents
import SipCore
import StoreKit
import SwiftUI
import UIKit

/// 11 Settings: appearance, app icon, hydration rows, connected sources, help.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    static let icons: [(name: String, icon: String?, preview: String)] = [
        ("Ocean", nil, "AppIconPreview-Ocean"), ("Paper", "AppIcon-Paper", "AppIconPreview-Paper"),
        ("Midnight", "AppIcon-Midnight", "AppIconPreview-Midnight"), ("Clown Fish", "AppIcon-Clown", "AppIconPreview-Clown"),
    ]

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Appearance", selection: Binding(get: { model.profile.appearance }, set: { v in model.updateProfile { $0.appearance = v } })) {
                    ForEach(Appearance.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: SipSpace.l) {
                        ForEach(Self.icons, id: \.name) { item in
                            Button {
                                model.updateProfile { $0.appIcon = item.icon }
                                UIApplication.shared.setAlternateIconName(item.icon)
                            } label: {
                                VStack(spacing: SipSpace.xs) {
                                    Image(item.preview).resizable().frame(width: 60, height: 60).clipShape(.rect(cornerRadius: 14))
                                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(model.profile.appIcon == item.icon ? SipColor.link : .clear, lineWidth: 3))
                                    Text(item.name).font(SipFont.caption).foregroundStyle(SipColor.textPrimary)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(item.name) app icon")
                            .accessibilityAddTraits(model.profile.appIcon == item.icon ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, SipSpace.s)
                }
                NavigationLink("Reef theme", value: Route.themes)
            }
            Section("Hydration") {
                NavigationLink(value: Route.goalBody) { LabeledContent("Goal and body", value: model.fmt(model.goalML)) }
                NavigationLink(value: Route.reminders) { LabeledContent("Reminders", value: model.profile.reminders.enabled ? "On" : "Off") }
                NavigationLink(value: Route.drinks) { LabeledContent("Drinks and cups", value: "\(model.profile.presets.count)") }
                NavigationLink(value: Route.units) { LabeledContent("Units", value: model.unit.displayName) }
                NavigationLink("Shortcuts and Siri", value: Route.shortcuts)
            }
            Section("Connected") {
                NavigationLink(value: Route.connectHealth) {
                    LabeledContent("Apple Health", value: healthText)
                }
                #if DEBUG
                NavigationLink("Smart bottle", value: Route.smartBottle)
                #endif
            }
            Section {
                NavigationLink("Privacy and data", value: Route.privacy)
                NavigationLink("Help and feedback", value: Route.help)
            } footer: {
                Text("Sip \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
            }
        }
        .navigationTitle("Settings")
        .accessibilityIdentifier("screen.11")
    }

    private var healthText: String {
        switch model.health.status {
        case .unavailable: "Not on this device"
        case .notDetermined: "Not connected"
        case .authorized: "Connected"
        case .denied: "Off in Settings"
        }
    }
}

/// 37 Units: volume, progress style and the day start. Changing the day start re-buckets history.
struct UnitsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section("Volume") {
                Picker("Volume", selection: Binding(get: { model.unit }, set: { v in model.updateProfile { $0.volumeUnit = v } })) {
                    ForEach(VolumeUnit.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                Picker("Progress", selection: Binding(get: { model.profile.progressStyle }, set: { v in model.updateProfile { $0.progressStyle = v } })) {
                    ForEach(ProgressStyle.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: { Text("Show progress as") }
            Section {
                TimeRow(title: "Day starts at", minutes: model.profile.dayStartMinutes) { model.changeDayStart($0) }
            } footer: {
                Text("Drinks before this time count toward the day before. A US cup is 237 ml.")
            }
        }
        .navigationTitle("Units")
        .accessibilityIdentifier("screen.37")
    }
}

/// 38 Shortcuts: every listed action exists as an App Intent (C-16).
struct ShortcutsView: View {
    var body: some View {
        List {
            Section {
                ForEach(["Log a glass in Sip", "Log a coffee in Sip", "How much water have I had in Sip", "Pause nudges in Sip",
                         "Start run mode in Sip", "Open Pour in Sip", "Scan a bottle in Sip", "Undo last drink in Sip"], id: \.self) {
                    Label("\u{201C}\($0)\u{201D}", systemImage: "mic.fill").font(SipFont.row)
                }
            } header: { Text("Say to Siri") }
            Section {
                SipRow(symbol: "drop.fill", title: "Add a glass", subtitle: "Logs 250 ml without opening Sip")
                SipRow(symbol: "iphone.gen3.radiowaves.left.and.right", title: "Open Pour", subtitle: "Tilt to pour")
                SipRow(symbol: "camera.viewfinder", title: "Scan a bottle", subtitle: "Measure what you drank")
            } header: {
                Text("Action button")
            } footer: {
                Text("Settings › Action Button › Shortcut, then pick a Sip action.")
            }
            Section {
                Text("1. Open Settings › Accessibility › Touch › Back Tap.\n2. Choose Double Tap or Triple Tap.\n3. Pick the \u{201C}Log a glass\u{201D} shortcut.")
                    .font(SipFont.body)
            } header: {
                Text("Back Tap")
            } footer: {
                Text("Back Tap is an iPhone setting. Sip cannot turn it on for you.")
            }
            Section {
                SiriTipView(intent: LogGlassIntent())
                ShortcutsLink()
            }
        }
        .navigationTitle("Shortcuts")
        .accessibilityIdentifier("screen.38")
    }
}

/// 39 Privacy and data: toggles, export, storage and delete.
struct PrivacyDataView: View {
    @Environment(AppModel.self) private var model
    @State private var exportURL: URL?
    @State private var showDelete = false

    var body: some View {
        Form {
            Section {
                Toggle("Write water to Health", isOn: Binding(get: { model.profile.healthWrite }, set: { on in
                    if on { model.moment = .connectHealth } else { model.updateProfile { $0.healthWrite = false } }
                }))
                Toggle("iCloud sync", isOn: Binding(get: { model.profile.iCloudSync }, set: { on in model.updateProfile { $0.iCloudSync = on } }))
                    .disabled(!SharedStore.cloudKitSigned)
                Toggle("Share with my duo", isOn: Binding(get: { model.profile.shareWithDuo }, set: { on in model.updateProfile { $0.shareWithDuo = on } }))
            } footer: {
                Text("iCloud sync takes effect the next time Sip opens. Your duo sees your daily percent and streak only.")
            }
            if let error = SharedStore.defaults.string(forKey: SharedStore.Keys.syncError), model.profile.iCloudSync {
                Section { Label("iCloud did not open: \(error). Drinks stay on this iPhone.", systemImage: "exclamationmark.icloud") }
            }
            Section("Your data") {
                LabeledContent("Drinks", value: model.entries.count.formatted())
                LabeledContent("Storage used", value: model.storeSizeText)
                Button("Export everything (CSV)") { exportURL = model.exportCSV() }
                if let exportURL { ShareLink("Share export", item: exportURL) }
                NavigationLink("Privacy at a glance", value: Route.privacyGlance)
            }
            Section {
                Button("Delete all my data", role: .destructive) { showDelete = true }
            }
        }
        .navigationTitle("Privacy and data")
        .sheet(isPresented: $showDelete) { DeleteAllSheet() }
        .accessibilityIdentifier("screen.39")
    }
}

/// 53 Delete all data: export first, then remove everything and return to onboarding.
struct DeleteAllSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var deleting = false

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.l) {
            Text("Delete everything?").font(SipFont.largeTitle)
            Text("Every drink, your reef, check-ins, settings, reminders, Live Activities and widget data are removed. Water Sip saved to Apple Health is removed too. This cannot be undone.")
                .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
            if let exportURL {
                ShareLink("Share your CSV", item: exportURL).buttonStyle(.sipSecondary)
            } else {
                Button("Export a CSV first") { exportURL = model.exportCSV() }.buttonStyle(.sipSecondary)
            }
            Button(deleting ? "Deleting…" : "Delete everything", role: .destructive) {
                deleting = true
                Task {
                    await model.deleteAllData()
                    dismiss()
                }
            }
            .buttonStyle(SipButtonStyle(kind: .destructive))
            .disabled(deleting)
            Button("Cancel") { dismiss() }.frame(maxWidth: .infinity).padding(.top, SipSpace.s)
        }
        .padding(SipSpace.xl)
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("screen.53")
    }
}

/// 40 Help: tour replay, how the reef grows, FAQ, feedback and rating.
struct HelpView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.requestReview) private var requestReview
    @State private var feedback: FeedbackItem?

    struct FeedbackItem: Identifiable { let id = UUID(); let image: UIImage? }

    var body: some View {
        List {
            Section {
                Button("Replay the tour") { model.updateProfile { $0.onboardingDone = false; $0.onboardingStep = 1 } }
                DisclosureGroup("How the reef grows") {
                    Text("Each glass of 100 ml or more adds a fish for the day. Each goal day grows coral, and a new colony appears every 5 goal days. Rare fish visit on streak days. Nothing is ever taken away.")
                        .font(SipFont.body)
                }
            }
            Section("Questions") {
                faq("Why is my goal 2,500 ml?", "It comes from your weight, activity and climate. See How your goal works for each line.")
                faq("Does coffee count?", "Yes, at 80% by default. You can change any drink in Drinks and cups.")
                faq("What does my duo see?", "Your daily percent and streak. Never what you drink.")
                faq("Can I use Sip without an account?", "Yes. Sip works fully on your phone. iCloud sync is optional.")
            }
            Section {
                Button("Send feedback") { feedback = FeedbackItem(image: Self.snapshot()) }
                Button("Rate Sip") { requestReview() }
            } footer: {
                Text("Shake your iPhone anywhere in Sip to send feedback with a screenshot. Nothing is sent without you choosing where.")
            }
        }
        .navigationTitle("Help")
        .sheet(item: $feedback) { item in FeedbackComposer(image: item.image) }
        .accessibilityIdentifier("screen.40")
    }

    private func faq(_ q: String, _ a: String) -> some View {
        DisclosureGroup(q) { Text(a).font(SipFont.body).foregroundStyle(SipColor.textSecondary) }
    }

    @MainActor static func snapshot() -> UIImage? {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow else { return nil }
        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
    }
}

/// Feedback through the system share sheet only (D-15): no third-party SDK.
struct FeedbackComposer: View {
    let image: UIImage?
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("What happened?") { TextEditor(text: $text).frame(minHeight: 120) }
                if let image {
                    Section("Screenshot") { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240) }
                }
                Section {
                    if let image {
                        ShareLink(item: Image(uiImage: image), message: Text(text), preview: SharePreview("Sip feedback", image: Image(uiImage: image))) {
                            Label("Share feedback", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        ShareLink(item: text) { Label("Share feedback", systemImage: "square.and.arrow.up") }
                    }
                }
            }
            .navigationTitle("Feedback")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}

/// 41 Smart bottle: a simulated provider in debug builds only (D-08).
struct SmartBottleView: View {
    @State private var paired = false
    @State private var level = 0.62
    @State private var glow = true

    var body: some View {
        Form {
            Section {
                if paired {
                    LabeledContent("Bottle", value: "Simulated bottle")
                    LabeledContent("Level", value: "\(Int(level * 750)) of 750 ml")
                    Slider(value: $level, in: 0...1)
                    LabeledContent("Battery", value: "84%")
                    Toggle("Glow when it is time to sip", isOn: $glow)
                    Button("Forget bottle", role: .destructive) { paired = false }
                } else {
                    Button("Pair a bottle") { paired = true }
                }
            } footer: {
                Text("Debug builds only. No real bottle is supported yet, so release builds hide this screen.")
            }
        }
        .navigationTitle("Smart bottle")
        .accessibilityIdentifier("screen.41")
    }
}

/// 72 Privacy at a glance, generated from the data inventory so it cannot drift.
struct PrivacyGlanceView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ForEach(PrivacyInventory.facts(iCloudSync: model.profile.iCloudSync, shareWithDuo: model.profile.shareWithDuo)) { fact in
                SipRow(symbol: fact.symbol, title: fact.title, subtitle: fact.detail)
            }
            Section {
                NavigationLink("See all my data", value: Route.privacy)
                Link("Privacy policy", destination: URL(string: "https://example.com/sip/privacy")!)
            } footer: {
                Text("The privacy policy link is a placeholder until the owner publishes the real page.")
            }
        }
        .navigationTitle("Privacy at a glance")
        .accessibilityIdentifier("screen.72")
    }
}

/// 73 Connect Apple Health: exactly the types requested, from the inventory. Heart rate is never read.
struct ConnectHealthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var result: HealthService.Status?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Image(systemName: "heart.fill").scaledFont(32).foregroundStyle(.white)
                    .frame(width: 64, height: 64).background(SipColor.danger, in: .rect(cornerRadius: 16))
                    .accessibilityHidden(true)
                Text("Connect Apple Health").font(SipFont.largeTitle)
                Text("Sip asks for exactly this:").font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                VStack(spacing: 0) {
                    ForEach(PrivacyInventory.healthTypes(sleepOn: model.profile.sleepOn), id: \.name) { item in
                        HStack {
                            Text(item.name).font(SipFont.row)
                            Spacer()
                            Text(item.access).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                        }
                        .padding(.vertical, SipSpace.m)
                        Divider()
                    }
                }
                Text("Heart rate is never read.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                if let result { statusLine(result) }
                Button("Continue") {
                    Task {
                        let status = await model.health.requestAuthorization(sleep: model.profile.sleepOn)
                        result = status
                        model.updateProfile { $0.healthWrite = status == .authorized; $0.useWorkouts = status == .authorized }
                        if status == .authorized {
                            if let kg = await model.health.latestWeightKg() { model.updateProfile { $0.weightKg = kg.rounded() } }
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.sipPrimary)
                Button("Not now") { dismiss() }.frame(maxWidth: .infinity)
            }
            .padding(SipSpace.xl)
        }
        .accessibilityIdentifier("screen.73")
    }

    /// 42: distinct messages for unavailable, denied and not answering.
    @ViewBuilder private func statusLine(_ status: HealthService.Status) -> some View {
        switch status {
        case .unavailable: Label("Health is not available on this device.", systemImage: "exclamationmark.triangle")
        case .denied:
            VStack(alignment: .leading) {
                Label("Health access is off for Sip.", systemImage: "hand.raised")
                Text("Turn it on in Settings › Health › Data Access & Devices › Sip.").font(SipFont.footnote)
            }
        case .notDetermined: Label("Health did not answer. Try again.", systemImage: "arrow.clockwise")
        case .authorized: Label("Connected", systemImage: "checkmark.circle.fill").foregroundStyle(SipColor.success)
        }
    }
}

/// 77 Watch and iPhone differ: shown only when automatic merge cannot decide.
/// Merge is a union by entry id, so this lists drinks present on one device only.
struct LedgerConflictSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let onlyOnWatch: [DrinkEntry]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(onlyOnWatch) { EntryRow(entry: $0) }
                } header: {
                    Text("On your Watch, not on this iPhone")
                } footer: {
                    Text("Adding them never counts a drink twice: each drink has its own id.")
                }
                Section {
                    Button("Add it to iPhone") {
                        for e in onlyOnWatch { model.log(e.kind, volumeML: e.volumeML, at: e.loggedAt, source: .watch, note: e.note) }
                        dismiss()
                    }
                    Button("Check each drink") { dismiss() }
                }
            }
            .navigationTitle("Watch and iPhone differ")
        }
        .accessibilityIdentifier("screen.77")
    }
}

/// 12 Sip Plus: StoreKit 2 with live prices, intro eligibility, restore and every purchase state (G-06).
struct PlusPaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selected = "sip.plus.yearly"

    var body: some View {
        let store = model.store
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Text("Sip Plus").font(SipFont.largeTitle)
                    Text("Logging, reminders and the coral reef stay free.").font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                    VStack(alignment: .leading, spacing: SipSpace.m) {
                        benefit("sun.max.fill", "Thirst forecast", "Hour by hour, with the weather.")
                        benefit("figure.run", "Run mode", "Top up before, recover after.")
                        benefit("paintpalette.fill", "Reef themes", "Kelp forest, Lagoon and Night reef.")
                        benefit("person.3.fill", "A circle of five", "Hydrate with more friends.")
                        benefit("applewatch", "Watch and widgets", "Log from your wrist and Home Screen.")
                    }
                    if store.hasPlus {
                        Label { Text("You have Sip Plus").foregroundStyle(SipColor.textPrimary) } icon: { Image(systemName: "checkmark.seal.fill").foregroundStyle(SipColor.success) }.font(SipFont.headline)
                        if let note = store.renewalNote { Text(note).font(SipFont.footnote) }
                        Button("Manage subscription") {
                            Task {
                                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                                    try? await AppStore.showManageSubscriptions(in: scene)
                                }
                            }
                        }
                    } else if store.products.isEmpty {
                        if case .failed(let why) = store.state { Text(why).font(SipFont.footnote) } else { ProgressView() }
                        Button("Try again") { Task { await store.load() } }
                    } else {
                        ForEach(store.products, id: \.id) { product in
                            Button { selected = product.id } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(product.displayName).font(SipFont.headline)
                                        Text("\(product.displayPrice) per \(product.subscription?.subscriptionPeriod.unit == .year ? "year" : "month")")
                                            .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: selected == product.id ? "checkmark.circle.fill" : "circle").foregroundStyle(SipColor.link)
                                }
                                .padding(SipSpace.l)
                                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                            }
                            .buttonStyle(.plain)
                        }
                        stateLine
                        if let product = store.products.first(where: { $0.id == selected }) {
                            let trial = store.introEligible && product.subscription?.introductoryOffer != nil && product.id == "sip.plus.yearly"
                            Button(trial ? "Try free, then \(product.displayPrice) a year" : (product.id == "sip.plus.yearly" ? "Start yearly plan" : "Start monthly plan")) {
                                Task { await store.purchase(product) }
                            }
                            .buttonStyle(.sipPrimary)
                            .disabled(store.state == .purchasing)
                        }
                    }
                    Button("Restore purchases") { Task { await store.restore() } }.frame(maxWidth: .infinity)
                    Text("Plans renew automatically until cancelled in Settings › Apple Account › Subscriptions. Cancel at least 24 hours before the end of a period to avoid the next charge.")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    HStack {
                        Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!).minTapTarget()
                        Link("Privacy", destination: URL(string: "https://example.com/sip/privacy")!).minTapTarget()
                    }
                    .font(SipFont.footnote)
                }
                .padding(SipSpace.xl)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .onChange(of: store.state) { _, state in
            if state == .purchased { dismiss() }
        }
        .accessibilityIdentifier("screen.12")
    }

    @ViewBuilder private var stateLine: some View {
        switch model.store.state {
        case .pending: Text("Waiting for approval. Plus turns on as soon as it is approved.").font(SipFont.footnote)
        case .cancelled: Text("Purchase cancelled. You were not charged.").font(SipFont.footnote)
        case .failed(let why): Text(why).font(SipFont.footnote)
        case .restoring: ProgressView("Restoring…")
        default: EmptyView()
        }
    }

    private func benefit(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: SipSpace.m) {
            Image(systemName: symbol).foregroundStyle(SipColor.link).frame(width: 28)
            VStack(alignment: .leading) {
                Text(title).font(SipFont.headline)
                Text(detail).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            }
        }
    }
}

/// 54 Welcome to Sip Plus: once per purchase; the night reef opens and the Moon Jelly arrives.
struct PlusWelcomeView: View {
    @Environment(\.dismiss) private var dismiss
    /// Its own world: the night reef with the Moon Jelly that Plus brings (TU3.06).
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some View {
        ZStack {
            SceneView(camera: .garden, lighting: .night, corals: 4)
                .environment(world)
                .ignoresSafeArea()
                .onAppear { world.sync(fishCount: 6, foundIDs: ["moonJelly", "blueTang", "nightTetra"]) }
                .accessibilityHidden(true)
            VStack {
                Spacer()
                // A dark panel keeps the text readable over the reef art.
                VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("Welcome to Sip Plus").font(SipFont.largeTitle).foregroundStyle(.white)
                Text("The night reef is open, and a Moon Jelly joined your reef.").font(SipFont.body).foregroundStyle(.white)
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Label("Thirst forecast", systemImage: "sun.max.fill")
                    Label("Run mode", systemImage: "figure.run")
                    Label("Reef themes", systemImage: "paintpalette.fill")
                    Label("Widgets and Watch", systemImage: "applewatch")
                }
                .foregroundStyle(.white)
                Button("Dive in") { dismiss() }.buttonStyle(.sipPrimary)
                }
                .padding(SipSpace.xl)
                .background(Color.black.opacity(0.85), in: .rect(cornerRadius: 32))
            }
            .padding(SipSpace.margin)
        }
        .accessibilityIdentifier("screen.54")
    }
}

/// 14 Sync choice (D-04): iCloud sync, not an account.
struct SyncChoiceView: View {
    @Environment(AppModel.self) private var model
    var onBack: (() -> Void)?
    let next: () -> Void
    @State private var accountText: String?

    var body: some View {
        VStack(spacing: 0) {
            OnboardingTopBar(onBack: onBack, index: 2)
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Image(systemName: "icloud.fill").font(.system(size: 30)).foregroundStyle(SipColor.action)
                        .frame(width: 60, height: 60)
                        .background(.white, in: .rect(cornerRadius: 16))
                        .accessibilityHidden(true)
                    OnboardingHeading(title: "Keep your reef on all your devices",
                                      detail: "iCloud sync copies your drinks, reef and settings to your private iCloud. Only you can read it.")
                    if let accountText {
                        Text(accountText).sipText(.footnote).foregroundStyle(SipColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, SipSpace.floatingMargin)
                .padding(.top, SipSpace.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            // When iCloud cannot be used, the line above says why and "Not now" is the only way on,
            // instead of a faded button nobody can press.
            let unavailable = accountText != nil && accountText?.hasPrefix("Signed") == false
            VStack(spacing: SipSpace.s) {
                if unavailable {
                    Button("Not now") { next() }.buttonStyle(.sipOnScene)
                } else {
                    Button("Turn on iCloud sync") {
                        model.updateProfile { $0.iCloudSync = true }
                        next()
                    }
                    .buttonStyle(.sipOnScene)
                    Button { next() } label: {
                        Text("Not now").sipText(.button).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                Text("No account needed. Sip works fully on your phone.").sipText(.caption).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, SipSpace.m)
            .onboardingScrim()
        }
        .task { accountText = await CloudStatus.describe() }
        .accessibilityIdentifier("screen.14")
    }
}

import AppIntents
import CloudKit

enum CloudStatus {
    static func describe() async -> String {
        guard SharedStore.cloudKitSigned else { return "iCloud sync is not included in this build of Sip." }
        return switch try? await CKContainer(identifier: SharedStore.cloudContainer).accountStatus() {
        case .available: "Signed in to iCloud."
        case .noAccount: "You are not signed in to iCloud. You can turn sync on later in Privacy and data."
        case .restricted: "iCloud is restricted on this iPhone."
        case .temporarilyUnavailable: "iCloud is busy. You can turn sync on later."
        default: "iCloud could not be checked. You can turn sync on later."
        }
    }
}
