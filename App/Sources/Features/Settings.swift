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
            Section(plain: "Appearance") {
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
                link(.themes, "paintpalette.fill", SipColor.violet, "Reef theme", model.profile.reefTheme.displayName)
            }
            Section(plain: "Hydration") {
                link(.goalBody, "target", SipColor.action, "Goal and body", model.fmt(model.goalML))
                link(.reminders, "bell.fill", SipColor.action, "Reminders",
                     model.profile.reminders.enabled ? model.profile.reminders.style.displayName : "Off")
                link(.drinks, "cup.and.saucer.fill", SipColor.warmth, "Drinks and cups", "\(model.profile.presets.count)")
                link(.units, "ruler.fill", SipColor.success, "Units", model.unit.displayName)
                link(.shortcuts, "mic.fill", SipColor.violet, "Shortcuts and Siri")
            }
            Section(plain: "Connected") {
                link(.connectHealth, "heart.fill", SipColor.danger, "Apple Health", healthText)
            }
            Section {
                link(.privacy, "lock.fill", SipColor.success, "Privacy and data")
                link(.help, "questionmark.circle.fill", SipColor.action, "Help and feedback")
            } footer: {
                ListNote("Sip \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
            }
            #if DEBUG
            // Debug only (D-08), last so it never sits half under the screen edge of the first page.
            Section { link(.smartBottle, "waterbottle.fill", SipColor.action, "Smart bottle") }
            #endif
        }
        .navigationTitle("Settings")
        .plainList()
        .accessibilityIdentifier("screen.11")
    }

    private func link(_ route: Route, _ symbol: String, _ tint: Color, _ title: String, _ value: String? = nil) -> some View {
        NavigationLink(value: route) {
            SipRow(symbol: symbol, tint: tint, title: title) {
                if let value { Text(value).sipText(.footnote).foregroundStyle(SipColor.textSecondary) }
            }
        }
        // The row already holds its 54 pt height; the list's own vertical inset would double it.
        .listRowInsets(EdgeInsets(top: 0, leading: SipSpace.l, bottom: 0, trailing: SipSpace.l))
    }

    private var healthText: String {
        switch model.health.status {
        case .unavailable: "Not on this device"
        case .notDetermined: "Not connected"
        // Allowed in Health, but Sip's own switch decides whether it writes.
        case .authorized: model.profile.healthWrite ? "Connected" : "Off"
        case .denied: "Off in Settings"
        }
    }
}

// MARK: - The pack's settings row (TU7c.G), shared by the 07 sub-screens

extension Font {
    /// The row title: the rowTitle role (16 semibold rounded) on the callout text style, so it follows Dynamic Type
    /// as a system style (the audit flags `sipText` sizes as partially supported).
    static let settingTitle = Font.system(.callout, design: .rounded, weight: .semibold)
    static let settingDetail = Font.system(.footnote, design: .rounded, weight: .medium)
    static let settingValue = Font.system(.subheadline, design: .rounded, weight: .medium)
}

/// A row label: an optional tinted icon tile, the semibold title and an optional grey subline.
struct SettingLabel: View {
    var symbol: String?
    var tint: Color = SipColor.action
    let title: String
    var subtitle: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: SipSpace.m) {
            // The decorative icon gives its width to the text at accessibility sizes, as in `SipRow`.
            if let symbol, !typeSize.isAccessibilitySize { IconTile(symbol: symbol, accent: tint) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.settingTitle).foregroundStyle(SipColor.textPrimary)
                if let subtitle { Text(subtitle).font(.settingDetail).foregroundStyle(SipColor.textSecondary) }
            }
            // Wraps beside a switch or value at large text instead of being cut off.
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The grey value at the trailing edge of a row.
struct SettingValue: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.settingValue).foregroundStyle(SipColor.textSecondary).multilineTextAlignment(.trailing)
    }
}

/// The light disclosure chevron the pack draws on rows that open something.
struct SettingChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(uiColor: .tertiaryLabel))
            .accessibilityHidden(true)
    }
}

/// A switch row: the pack's label and its green switch.
struct SettingToggle: View {
    let title: String
    var symbol: String?
    var tint: Color = SipColor.action
    var subtitle: String?
    @Binding var isOn: Bool

    init(_ title: String, symbol: String? = nil, tint: Color = SipColor.action, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.subtitle = subtitle
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) { SettingLabel(symbol: symbol, tint: tint, title: title, subtitle: subtitle) }
            .tint(SipColor.success)
    }
}

/// A choice row: grey value and chevron, the options in a menu (no gesture, U-07).
struct SettingPicker<Value: Hashable, Options: View>: View {
    let title: String
    let value: String
    @Binding var selection: Value
    @ViewBuilder let options: Options
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Menu {
            Picker(title, selection: $selection) { options }
        } label: {
            // At accessibility sizes the value goes under the title, which then keeps its words whole.
            let stacked = typeSize.isAccessibilitySize
            let pair = stacked ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            HStack {
                pair {
                    SettingLabel(title: title)
                    if !stacked { Spacer(minLength: SipSpace.s) }
                    SettingValue(value)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                SettingChevron()
            }
            .rowTapArea()
        }
        .accessibilityValue(value)
    }
}

/// The pack's compact stepper: a grey pill with minus in ink and plus in Sip Blue, 44 pt tall to tap.
struct CompactStepper: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    var spoken: (Int) -> String = { "\($0)" }

    var body: some View {
        HStack(spacing: 0) {
            button("minus", -step, SipColor.textPrimary)
            button("plus", step, SipColor.link)
        }
        .background { Capsule().fill(SipColor.textPrimary.opacity(0.07)).frame(height: 30).padding(.horizontal, 8) }
        // Each button is 44 pt wide to tap; the pill is drawn, and laid out, 8 pt inside that on each side.
        .padding(.horizontal, -8)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken(value))
        .accessibilityAdjustableAction { direction in change(direction == .increment ? step : -step) }
    }

    private func button(_ symbol: String, _ delta: Int, _ colour: Color) -> some View {
        let enabled = range.contains(value + delta)
        return Button { withAnimation(SipMotion.tap) { change(delta) } } label: {
            Image(systemName: symbol).font(.subheadline.weight(.semibold))
                // Past this size the two symbols outgrow their halves of the pill and run together.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(colour.opacity(enabled ? 1 : 0.3))
                .frame(width: 36, height: 44)
                .frame(width: 44, alignment: delta < 0 ? .trailing : .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
    }

    private func change(_ delta: Int) { value = min(max(value + delta, range.lowerBound), range.upperBound) }
}

extension View {
    /// The pack's row rhythm: the content sets the height (44 pt at least, 54 with an icon tile), with no list inset
    /// above or below it.
    /// `vertical` is smaller on rows whose control is already 44 pt tall (the compact stepper).
    func settingRow(vertical: CGFloat = 9) -> some View {
        padding(.vertical, vertical).frame(minHeight: 44)
            .listRowInsets(EdgeInsets(top: 0, leading: SipSpace.l, bottom: 0, trailing: SipSpace.l))
    }

    /// A button that fills a setting row is as tall to tap as the row: `settingRow`'s padding lies outside the button,
    /// so its hit shape reaches 11 pt past its content.
    func rowTapArea() -> some View {
        contentShape([.interaction, .accessibility], Rectangle().inset(by: -11))
    }

    /// The pack's list rhythm for these rows: compact section gaps, and rows as short as 44 pt.
    func settingList() -> some View {
        listSectionSpacing(.compact).environment(\.defaultMinListRowHeight, 44)
    }
}

/// 37 Units: volume, progress style and the day start. Changing the day start re-buckets history.
struct UnitsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section(plain: "Volume") {
                Picker("Volume", selection: Binding(get: { model.unit }, set: { v in model.updateProfile { $0.volumeUnit = v } })) {
                    ForEach(VolumeUnit.allCases) { Text($0.displayName).font(.settingTitle).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                Picker("Progress", selection: Binding(get: { model.profile.progressStyle }, set: { v in model.updateProfile { $0.progressStyle = v } })) {
                    ForEach(ProgressStyle.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: { ListNote("Show progress as", header: true) }
            Section {
                TimeRow(title: "Day starts at", minutes: model.profile.dayStartMinutes) { model.changeDayStart($0) }
            } footer: {
                ListNote("Drinks before this time count toward the day before. A US cup is 237 ml.")
            }
        }
        .navigationTitle("Units")
        .plainList()
        .settingList()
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
                    SettingLabel(symbol: "mic.fill", tint: SipColor.violet, title: $0).settingRow()
                }
            } header: { ListNote("Say to Siri", header: true) }
            Section {
                Group {
                    SettingLabel(symbol: "drop.fill", title: "Add a glass", subtitle: "Logs 250 ml without opening Sip")
                    SettingLabel(symbol: "iphone.gen3.radiowaves.left.and.right", title: "Open Pour", subtitle: "Tilt to pour")
                    SettingLabel(symbol: "camera.viewfinder", title: "Scan a bottle", subtitle: "Measure what you drank")
                }
                .settingRow()
            } header: {
                ListNote("Action button", header: true)
            } footer: {
                ListNote("Settings › Action Button › Shortcut, then pick a Sip action.")
            }
            Section {
                Text("1. Open Settings › Accessibility › Touch › Back Tap.\n2. Choose Double Tap or Triple Tap.\n3. Pick the \u{201C}Log a glass\u{201D} shortcut.")
                    .font(SipFont.body)
            } header: {
                ListNote("Back Tap", header: true)
            } footer: {
                ListNote("Back Tap is an iPhone setting. Sip cannot turn it on for you.")
            }
            Section {
                SiriTipView(intent: LogGlassIntent())
                ShortcutsLink()
            }
        }
        .navigationTitle("Shortcuts")
        .plainList()
        .settingList()
        .accessibilityIdentifier("screen.38")
    }
}

/// 39 Privacy and data: toggles, export, storage and delete.
struct PrivacyDataView: View {
    @Environment(AppModel.self) private var model
    @State private var exportURLs: [URL] = []
    @State private var showDelete = false

    var body: some View {
        Form {
            ListTitle("Privacy and data")
            Section {
                Group {
                    SettingToggle("Write water to Health", symbol: "heart.fill", tint: SipColor.coral, isOn: Binding(get: { model.profile.healthWrite }, set: { on in
                        if on { model.moment = .connectHealth } else { model.updateProfile { $0.healthWrite = false } }
                    }))
                    SettingToggle("iCloud sync", symbol: "icloud.fill", isOn: Binding(get: { model.profile.iCloudSync }, set: { on in model.updateProfile { $0.iCloudSync = on } }))
                        .disabled(!SharedStore.cloudKitSigned)
                    SettingToggle("Share with my duo", symbol: "person.2.fill", tint: SipColor.success,
                                  isOn: Binding(get: { model.profile.shareWithDuo }, set: { on in
                                      model.updateProfile { $0.shareWithDuo = on }
                                      Task { await model.publishDuo() }
                                  }))
                }
                .settingRow()
            } footer: {
                ListNote("iCloud sync takes effect the next time Sip opens. Your duo sees only your name, daily percent and streak.")
            }
            if let error = SharedStore.defaults.string(forKey: SharedStore.Keys.syncError), model.profile.iCloudSync {
                Section { Label("iCloud did not open: \(error). Drinks stay on this iPhone.", systemImage: "exclamationmark.icloud") }
            }
            Section(plain: "Your data") {
                Group {
                    LabeledContent { SettingValue(model.entries.count.formatted()) } label: { SettingLabel(title: "Drinks") }
                    LabeledContent { SettingValue(model.storeSizeText) } label: { SettingLabel(title: "Storage used") }
                    Button { exportURLs = model.exportCSV() } label: { Text("Export everything (CSV files)").font(.settingTitle).foregroundStyle(SipColor.link) }
                    if !exportURLs.isEmpty { ShareLink(items: exportURLs) { Text("Share your CSV files").font(.settingTitle).foregroundStyle(SipColor.link) } }
                    NavigationLink(value: Route.privacyGlance) { SettingLabel(title: "Privacy at a glance") }
                }
                .settingRow()
            }
            Section {
                Button(role: .destructive) { showDelete = true } label: { Text("Delete all my data").font(.settingTitle).foregroundStyle(SipColor.dangerText) }.settingRow()
            }
        }
        .navigationTitle("Privacy and data")
        .plainList(titleInPage: true)
        .settingList()
        .sheet(isPresented: $showDelete) { DeleteAllSheet() }
        .accessibilityIdentifier("screen.39")
    }
}

/// 53 Delete all data: export first, then remove everything and return to onboarding.
struct DeleteAllSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var exportURLs: [URL] = []
    @State private var deleting = false

    var body: some View {
        // S0903: a part-height sheet, title 24 pt, body 15 pt, 20 pt margins.
        FittedSheet {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("Delete everything?").sipText(.statValue).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                Text("Every drink, your reef, check-ins, settings, reminders, Live Activities and widget data are removed. Water Sip saved to Apple Health is removed too. This cannot be undone.")
                    .sipText(.body).foregroundStyle(SipColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, SipSpace.xs)
                if !exportURLs.isEmpty {
                    ShareLink("Share your CSV files", items: exportURLs).buttonStyle(.sipSecondary)
                } else {
                    Button("Export CSV files first") { exportURLs = model.exportCSV() }.buttonStyle(.sipSecondary)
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
                Button("Cancel") { dismiss() }.sipText(.rowTitleSmall).minTapTarget()
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.l)
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(SipColor.surface)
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
                Group {
                    Button { model.updateProfile { $0.onboardingDone = false; $0.onboardingStep = 1 } } label: { linkText("Replay the tour") }
                    DisclosureGroup("How the reef grows") {
                        Text("Each glass of 100 ml or more adds a fish for the day. Each goal day grows coral, and a new colony appears every 5 goal days. Rare fish visit on streak days. Nothing is ever taken away.")
                            .font(SipFont.body)
                    }
                }
                .settingRow()
            }
            Section(plain: "Questions") {
                Group {
                    faq("Why is my goal 2,500 ml?", "It comes from your weight, activity and climate. See How your goal works for each line.")
                    faq("Does coffee count?", "Yes, at 80% by default. You can change any drink in Drinks and cups.")
                    faq("What does my duo see?", "Your name, daily percent and streak. Never what you drink.")
                    faq("Can I use Sip without an account?", "Yes. Sip works fully on your phone. iCloud sync is optional.")
                }
                .settingRow()
            }
            Section {
                Group {
                    Button { feedback = FeedbackItem(image: Self.snapshot()) } label: { linkText("Send feedback") }
                    Button { requestReview() } label: { linkText("Rate Sip") }
                }
                .settingRow()
            } footer: {
                ListNote("Shake your iPhone anywhere in Sip to send feedback with a screenshot. Nothing is sent without you choosing where.")
            }
        }
        .navigationTitle("Help")
        .plainList()
        .settingList()
        .disclosureGroupStyle(HelpDisclosureStyle())
        .sheet(item: $feedback) { item in FeedbackComposer(image: item.image) }
        .accessibilityIdentifier("screen.40")
    }

    private func linkText(_ title: String) -> some View {
        Text(title).font(.settingTitle).foregroundStyle(SipColor.link).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
    }

    private func faq(_ q: String, _ a: String) -> some View {
        DisclosureGroup(q) { Text(a).font(SipFont.body).foregroundStyle(SipColor.textSecondary) }
    }

    @MainActor static func snapshot() -> UIImage? {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow else { return nil }
        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
    }
}

/// The pack's question row: a semibold title and a light chevron that turns down while the answer shows.
private struct HelpDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: SipSpace.s) {
            Button { withAnimation(SipMotion.tap) { configuration.isExpanded.toggle() } } label: {
                HStack {
                    configuration.label.font(.settingTitle).foregroundStyle(SipColor.textPrimary)
                    Spacer(minLength: SipSpace.s)
                    SettingChevron().rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
                }
                .rowTapArea()
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            if configuration.isExpanded { configuration.content }
        }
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
                Section(plain: "What happened?") { TextEditor(text: $text).frame(minHeight: 120).accessibilityLabel("What happened?") }
                if let image {
                    Section(plain: "Screenshot") { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240) }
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
                    Button("Forget bottle", role: .destructive) { paired = false }.foregroundStyle(SipColor.dangerText)
                } else {
                    Button("Pair a bottle") { paired = true }
                }
            } footer: {
                ListNote("Debug builds only. No real bottle is supported yet, so release builds hide this screen.")
            }
        }
        .navigationTitle("Smart bottle")
        .plainList()
        .accessibilityIdentifier("screen.41")
    }
}

/// 72 Privacy at a glance, generated from the data inventory so it cannot drift.
struct PrivacyGlanceView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ListTitle("Privacy at a glance")
            ForEach(PrivacyInventory.facts(iCloudSync: model.profile.iCloudSync, shareWithDuo: model.profile.shareWithDuo)) { fact in
                SettingLabel(symbol: fact.symbol, tint: Self.tint(fact.symbol), title: fact.title, subtitle: fact.detail).settingRow()
            }
            Section {
                Group {
                    NavigationLink(value: Route.privacy) { SettingLabel(title: "See all my data") }
                    Link(destination: URL(string: "https://example.com/sip/privacy")!) { Text("Privacy policy").font(.settingTitle).foregroundStyle(SipColor.link) }
                }
                .settingRow()
            } footer: {
                ListNote("The privacy policy link is a placeholder until the owner publishes the real page.")
            }
        }
        .navigationTitle("Privacy at a glance")
        .plainList(titleInPage: true)
        .settingList()
        .accessibilityIdentifier("screen.72")
    }

    /// The pack's tile colour per fact.
    static func tint(_ symbol: String) -> Color {
        switch symbol {
        case "heart.fill": SipColor.coral
        case "person.2.fill": SipColor.success
        case "camera.fill": SipColor.violet
        case "location.fill": SipColor.teal
        case "hand.raised.fill": SipColor.warmth
        default: SipColor.action
        }
    }
}

/// 73 Connect Apple Health: exactly the types requested, from the inventory. Heart rate is never read.
struct ConnectHealthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var result: HealthService.Status?

    var body: some View {
        // S0105: icon tile, title, the request list on one soft card, then the two actions.
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                IconTile(symbol: "heart.fill", accent: SipColor.danger, size: 52)
                    .padding(.bottom, SipSpace.xs)
                Text("Connect Apple Health").sipText(.statValue).foregroundStyle(SipColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Sip asks for exactly this:").sipText(.body).foregroundStyle(SipColor.textSecondary)
                VStack(spacing: 0) {
                    ForEach(PrivacyInventory.healthTypes(), id: \.name) { item in
                        HStack {
                            Text(item.name).sipText(.body).foregroundStyle(SipColor.textSecondary)
                            Spacer()
                            Text(item.access).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                        }
                        .padding(.vertical, 13)
                    }
                }
                .padding(.horizontal, SipSpace.l)
                .padding(.vertical, SipSpace.xs)
                .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
                Text("Heart rate is never read.").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                if let result { statusLine(result) }
                Button("Continue") {
                    Task {
                        let status = await model.health.requestAuthorization()
                        result = status
                        model.updateProfile { $0.healthWrite = status == .authorized }
                        if status == .authorized {
                            if let kg = await model.health.latestWeightKg() { model.updateProfile { $0.weightKg = kg.rounded() } }
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.sipPrimary)
                .padding(.top, SipSpace.s)
                Button { dismiss() } label: {
                    Text("Not now").sipText(.rowTitle).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(.rect)
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.xl)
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

/// 77 Watch and iPhone differ: shown only when automatic merge cannot decide. The Watch holds these drinks and this iPhone
/// has never seen them: they were lost on the way, or everything was deleted here.
struct LedgerConflictSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var checking = false
    @State private var leftOut: Set<UUID> = []

    var body: some View {
        NavigationStack {
            List {
                ListTitle("Watch and iPhone differ", always: true)
                Section {
                    ForEach(model.onlyOnWatch) { entry in
                        if checking {
                            SettingToggle("\(entry.kind.displayName), \(model.fmt(entry.volumeML))", symbol: entry.kind.symbolName,
                                          subtitle: entry.loggedAt.formatted(date: .omitted, time: .shortened),
                                          isOn: Binding(get: { !leftOut.contains(entry.id) },
                                                        set: { if $0 { leftOut.remove(entry.id) } else { leftOut.insert(entry.id) } }))
                        } else {
                            EntryRow(entry: entry).accessibilityHint("")
                        }
                    }
                } header: {
                    ListNote("On your Watch, not on this iPhone", header: true)
                } footer: {
                    ListNote(checking ? "Drinks you turn off are not added, and Sip does not ask about them again."
                             : "Adding them never counts a drink twice: each drink has its own id.")
                }
                Section {
                    if checking {
                        Button("Save") { settle(adding: model.onlyOnWatch.map(\.id).filter { !leftOut.contains($0) }) }
                    } else {
                        Button(model.onlyOnWatch.count == 1 ? "Add it to iPhone" : "Add them to iPhone") { settle(adding: model.onlyOnWatch.map(\.id)) }
                        Button("Check each drink") { checking = true }
                    }
                }
            }
            .navigationTitle("Watch and iPhone differ")
            .plainList(titleInPage: true, always: true)
        }
        .accessibilityIdentifier("screen.77")
    }

    private func settle(adding ids: [UUID]) {
        model.settleWatch(adding: Set(ids))
        dismiss()
    }
}

/// 4.10: paywall wording comes from the product's introductory offer, so the paywall never shows a trial
/// the product does not have.
enum PaywallWording {
    /// "1 week", "3 days".
    static func length(value: Int, unit: Product.SubscriptionPeriod.Unit) -> String {
        let name = switch unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
        return "\(value) \(name)\(value == 1 ? "" : "s")"
    }

    /// The line under the yearly price: only when there is a free trial.
    static func line(trial: String?) -> String? { trial.map { "\($0) free first" } }

    static func button(price: String, yearly: Bool, trial: String?) -> String {
        if trial != nil { return "Try free, then \(price) a year" }
        return "Subscribe for \(price) a \(yearly ? "year" : "month")"
    }
}

/// 12 Sip Plus (S0801): StoreKit 2 with live prices, intro eligibility, restore and every purchase state (G-06),
/// on the night reef with a veil under the text.
struct PlusPaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selected = "sip.plus.yearly"
    @State private var world = ReefWorld.fromLaunchArguments()

    var body: some View {
        let store = model.store
        GeometryReader { page in
            ScrollView {
                // The page fills the screen so the offer sits at the foot, as S0801 draws it; it scrolls when text is large.
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: SipSpace.xl) {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("SIP PLUS").sipText(.goalLabel).tracking(1).opacity(0.85)
                            // The break S0801 draws; the system would balance it as "The night / reef opens."
                            Text("The night reef\nopens.").sipText(Self.headline).accessibilityAddTraits(.isHeader)
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            benefit("sun.max.fill", "Thirst forecast", "Hour by hour, with the weather")
                            benefit("figure.run", "Run mode", "Top up before, recover after")
                            benefit("paintpalette.fill", "Reef themes", "Kelp forest, lagoon and night reef")
                            benefit("person.3.fill", "A circle of five", "Hydrate with more friends")
                            benefit("applewatch", "Watch and widgets", "Log from your wrist and Home Screen")
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, SipSpace.xl)
                    .padding(.top, SipSpace.s)
                    Spacer(minLength: SipSpace.xl)
                    // One scroll view: a pinned footer taller than the space left squeezed its text (audit, U4).
                    VStack(spacing: SipSpace.m) {
                        if store.hasPlus {
                            owned(store)
                        } else {
                            Text("Logging, reminders and the coral reef stay free.").sipText(.footnote).foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                            plans(store)
                            stateLine.foregroundStyle(.white)
                            buy(store)
                            Text("Renews until cancelled in Settings › Apple Account › Subscriptions. Cancel at least 24 hours before the end of a period to avoid the next charge.")
                                .sipText(.caption).foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: SipSpace.s) {
                            Button("Restore purchases") { Task { await store.restore() } }.minTapTarget()
                            Text("·").accessibilityHidden(true)
                            Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!).minTapTarget()
                            Text("·").accessibilityHidden(true)
                            Link("Privacy", destination: URL(string: "https://example.com/sip/privacy")!).minTapTarget()
                        }
                        .sipText(.caption)
                        .foregroundStyle(.white)
                    }
                    .padding(.horizontal, SipSpace.margin)
                    .padding(.bottom, SipSpace.l)
                }
                .frame(minHeight: page.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            ZStack {
                SceneView(camera: .garden, lighting: .night, corals: 4, glowingJelly: true)
                    .onAppear { world.sync(fishCount: 2, foundIDs: ["moonJelly", "blueTang"]) }
                // The veil keeps text legible over the reef (S0801).
                LinearGradient(stops: [.init(color: Color(hex: 0x050B24).opacity(0.55), location: 0),
                                       .init(color: .clear, location: 0.35),
                                       .init(color: Color(hex: 0x050B24).opacity(0.85), location: 0.5),
                                       .init(color: Color(hex: 0x050B24).opacity(0.92), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .environment(world)
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .safeAreaInset(edge: .top, alignment: .leading) {
            RoundGlassButton(symbol: "xmark", label: "Close") { dismiss() }
                .padding(.horizontal, SipSpace.floatingMargin)
        }
        .environment(\.colorScheme, .dark)
        .onChange(of: store.state) { _, state in
            if state == .purchased { dismiss() }
        }
        .accessibilityIdentifier("screen.12")
    }

    /// S0801 and S0802 set the headline larger than the large title, so it breaks onto two lines.
    static let headline = SipTextStyle(size: 37, weight: .bold, relativeTo: .largeTitle)

    /// The free trial on the yearly plan, when this person can still have it.
    private func trial(_ product: Product) -> String? {
        guard product.id == "sip.plus.yearly", model.store.introEligible,
              let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        return PaywallWording.length(value: offer.period.value, unit: offer.period.unit)
    }

    @ViewBuilder private func plans(_ store: StoreService) -> some View {
        HStack(spacing: SipSpace.s) {
            if let yearly = store.yearly, let monthly = store.monthly {
                planCard(yearly, title: "Yearly", line: PaywallWording.line(trial: trial(yearly)))
                planCard(monthly, title: "Monthly", line: "Billed monthly")
            } else {
                // Prices not loaded yet: skeleton cards (4.10).
                ForEach(["Yearly", "Monthly"], id: \.self) { title in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).sipText(.footnote)
                        Text("$00.00").sipText(.statValue).redacted(reason: .placeholder)
                    }
                    .foregroundStyle(.white)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .sipGlass(.dark, in: .rect(cornerRadius: 18))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title), price loading")
                }
            }
        }
    }

    private func planCard(_ product: Product, title: String, line: String?) -> some View {
        let on = selected == product.id
        return Button { selected = product.id } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).sipText(.rowTitleSmall)
                    Spacer(minLength: 0)
                    // Only the chosen plan is ticked, as S0801 draws it; its border and the selected trait also mark it.
                    if on { Image(systemName: "checkmark.circle.fill").font(.title3).accessibilityHidden(true) }
                }
                .frame(minHeight: 24)
                Text(product.displayPrice).sipText(SipTextStyle(size: 26, weight: .heavy, relativeTo: .title2)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let line { Text(line).sipText(.caption).padding(.top, 2) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.vertical, 13).frame(maxWidth: .infinity, alignment: .topLeading)
            // Clear glass over the veil, as S0801 draws it; white text on it measured with the probe (U-08).
            .background(.white.opacity(on ? 0.14 : 0.08), in: .rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(on ? 1 : 0.35), lineWidth: on ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, product.displayPrice, line].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private func buy(_ store: StoreService) -> some View {
        if let product = store.products.first(where: { $0.id == selected }) {
            Button(PaywallWording.button(price: product.displayPrice, yearly: product.id == "sip.plus.yearly", trial: trial(product))) {
                Task { await store.purchase(product) }
            }
            .buttonStyle(.sipOnScene)
            .disabled(store.state == .purchasing)
        } else {
            if store.state == .loading { ProgressView().tint(.white) }
            Button("Try again") { Task { await store.load() } }
                .buttonStyle(.sipOnScene)
        }
    }

    @ViewBuilder private func owned(_ store: StoreService) -> some View {
        Label("You have Sip Plus", systemImage: "checkmark.seal.fill").sipText(.rowTitle).foregroundStyle(.white)
        if let note = store.renewalNote { Text(note).sipText(.footnote).foregroundStyle(.white) }
        Button("Manage subscription") {
            Task {
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                    try? await AppStore.showManageSubscriptions(in: scene)
                }
            }
        }
        .buttonStyle(.sipOnScene)
    }

    @ViewBuilder private var stateLine: some View {
        switch model.store.state {
        case .pending: Text("Waiting for approval. Plus turns on as soon as it is approved.").sipText(.footnote)
        case .cancelled: Text("Purchase cancelled. You were not charged.").sipText(.footnote)
        case .failed(let why): Text(why).sipText(.footnote)
        case .restoring: ProgressView("Restoring…").tint(.white)
        default: EmptyView()
        }
    }

    private func benefit(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .center, spacing: SipSpace.m) {
            Image(systemName: symbol).font(.callout.weight(.semibold))
                .frame(width: 34, height: 34).background(.white.opacity(0.14), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).sipText(.rowTitle)
                Text(detail).sipText(.footnote).opacity(0.85)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// 54 Welcome to Sip Plus (S0802): once per purchase. M-19: the lighting drops from day to night while the
/// Moon Jelly drifts in, then one success haptic. Reduce Motion and Low Power cross-fade to night; stills hold night.
struct PlusWelcomeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Its own world: the night reef with the Moon Jelly that Plus brings (TU3.06).
    @State private var world = ReefWorld.fromLaunchArguments()
    /// 0 is day, 1 is night.
    @State private var night = 0.0
    @State private var done = 0

    private var crossFade: Bool { reduceMotion || ReefWorld.frameInterval != nil }

    var body: some View {
        ZStack {
            Group {
                if crossFade {
                    ZStack {
                        SceneView(camera: .garden, lighting: .day, corals: 4)
                        SceneView(camera: .garden, lighting: .night, corals: 4, glowingJelly: true).opacity(night)
                    }
                } else {
                    SceneView(camera: .garden, lighting: .lerp(.day, .night, night), corals: 4, glowingJelly: true)
                }
            }
            .environment(world)
            .ignoresSafeArea()
            .accessibilityHidden(true)
            LinearGradient(stops: [.init(color: .clear, location: 0.35),
                                   .init(color: Color(hex: 0x050B24).opacity(0.85), location: 0.75),
                                   .init(color: Color(hex: 0x050B24).opacity(0.95), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .opacity(0.4 + 0.6 * night)
                .accessibilityHidden(true)
            FitOrScroll {
                VStack(alignment: .leading, spacing: SipSpace.m) {
                    Spacer()
                    Text("Welcome to\nSip Plus").sipText(PlusPaywallView.headline).accessibilityAddTraits(.isHeader)
                    Text("The night reef is open, and a Moon Jelly joined your reef.").sipText(.body)
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Thirst forecast", systemImage: "sun.max.fill")
                        Label("Run mode", systemImage: "figure.run")
                        Label("Reef themes", systemImage: "paintpalette.fill")
                        Label("Widgets and Watch", systemImage: "applewatch")
                    }
                    .sipText(.rowTitleSmall)
                    Button("Dive in") { dismiss() }.buttonStyle(.sipOnScene)
                        .padding(.top, 38).padding(.horizontal, -4)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SipSpace.xl)
                .padding(.bottom, SipSpace.m)
            }
        }
        .sensoryFeedback(.success, trigger: done)
        .accessibilityIdentifier("screen.54")
        .task {
            let day: Set<String> = ["blueTang", "nightTetra"], all = day.union(["moonJelly"])
            if world.fixedTime != nil {
                night = 1
                world.sync(fishCount: 3, foundIDs: all)
                return
            }
            world.sync(fishCount: 2, foundIDs: day)
            try? await Task.sleep(for: .milliseconds(300))
            if crossFade {
                withAnimation(.easeInOut(duration: 0.8)) { night = 1 }
                try? await Task.sleep(for: .milliseconds(800))
            } else {
                // Lighting is not animatable data: step it, each step re-renders the cached layers once.
                for step in 1...12 {
                    try? await Task.sleep(for: .milliseconds(110))
                    guard !Task.isCancelled else { return }
                    night = Double(step) / 12
                }
            }
            // Closed mid-change: no Moon Jelly and no haptic for a view that is gone.
            guard !Task.isCancelled else { return }
            world.sync(fishCount: 3, foundIDs: all)
            done += 1
        }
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
            // S0106: the heading on the sky; the account line sits in a glass capsule in the water above the
            // buttons, where the pack draws its chip, so it never lies bare across the waterline (A2-01).
            OnboardingBottomScroll {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Image(systemName: "icloud.fill").font(.system(size: 30)).foregroundStyle(SipColor.action)
                        .frame(width: 64, height: 64)
                        .background(.white, in: .rect(cornerRadius: 18))
                        .accessibilityHidden(true)
                    OnboardingHeading(title: "Keep your reef on\nall your devices",
                                      detail: "iCloud sync copies your drinks, reef and settings to your private iCloud. Only you can read it.")
                }
                .padding(.horizontal, SipSpace.margin)
                .padding(.top, SipSpace.l)
                Spacer(minLength: SipSpace.xxl)
                if let accountText {
                    Label(accountText, systemImage: "icloud")
                        .sipText(.tag).foregroundStyle(SipColor.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .sipGlass(.lightSolid, in: .capsule)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, SipSpace.margin)
                        .padding(.bottom, SipSpace.xl)
                }
            }
            // When iCloud cannot be used, the capsule says why and "Not now" is the only way on,
            // instead of a faded button nobody can press.
            let unavailable = accountText != nil && accountText?.hasPrefix("Signed") == false
            VStack(spacing: SipSpace.m) {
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
                    .padding(.top, 20)
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, SipSpace.m)
            .onboardingScrim()
        }
        .task {
            if let preview = Gallery.cloudPreview { accountText = preview } else { accountText = await CloudStatus.describe() }
        }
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
