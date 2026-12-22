import SipCore
import SwiftUI

/// 05 Log a drink: starred presets first, the other tools, a volume stepper and honest "counts as" copy.
struct LogDrinkSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var presetID: UUID?
    @State private var volume = 250
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Four across normally; two across at accessibility text sizes so labels never break mid-word.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: SipSpace.s), count: typeSize.isAccessibilitySize ? 2 : 4)
    }

    var body: some View {
        let presets = model.profile.presets.sorted { $0.starred && !$1.starred }
        let preset = presets.first { $0.id == presetID } ?? presets.first ?? DrinkPreset.defaults[0]
        let counted = HydrationCatalog.counted(volumeML: volume, factorPercent: preset.factorPercent)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    if let key = model.logDayKey, key != model.todayKey {
                        Label("Adding to \(DayBucketing.date(for: key)?.formatted(.dateTime.weekday(.wide).day().month()) ?? key)",
                              systemImage: "calendar")
                            .sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                    }
                    // Kinds: the starred presets first (S0301).
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: SipSpace.s) {
                            ForEach(presets) { p in
                                SipChip(title: p.name, symbol: p.kind.symbolName, selected: preset.id == p.id) {
                                    presetID = p.id
                                    volume = p.sizeML
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                    // The glass fills live as the dial turns.
                    HStack(alignment: .center, spacing: SipSpace.l) {
                        LiveGlass(fraction: min(1, Double(volume) / 750)).frame(width: 76, height: 104)
                            .overlay { StrawAndBubbles() }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(Units.number(volume, model.unit)).sipText(.dialNumber).monospacedDigit()
                                    .contentTransition(.numericText(value: Double(volume)))
                                Text(Units.suffix(model.unit)).sipText(.heroUnit)
                            }
                            .foregroundStyle(SipColor.textPrimary)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityHidden(true)
                            Text(countsAs(counted, preset))
                                .sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                                .accessibilityIdentifier("05.countsAs")
                        }
                    }
                    VolumeDial(volume: $volume, range: 10...2_000, unit: model.unit)
                    LazyVGrid(columns: columns, spacing: SipSpace.s) {
                        ForEach(SipConfig.sheetSizes.value, id: \.self) { ml in
                            SipPreset(title: model.fmt(ml), selected: volume == ml) { volume = ml }
                        }
                    }
                    Button {
                        withAnimation(SipMotion.rise) {
                            _ = model.log(preset.kind, volumeML: volume, at: dateForLog, factorPercent: preset.factorPercent)
                        }
                        model.logDayKey = nil
                        dismiss()
                    } label: {
                        Label("Add \(model.fmt(volume))", systemImage: "plus")
                    }
                    .buttonStyle(.sipPrimary)
                    // The drawn label drops the drink name; VoiceOver keeps it.
                    .accessibilityLabel("Add \(model.fmt(volume)) of \(preset.name.lowercased())")
                    .accessibilityIdentifier("05.commit")
                    Text("Other ways").sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary).accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, spacing: SipSpace.s) {
                        tool("Pour", "iphone", .pour)
                        tool("Scan", "viewfinder", .scan)
                        tool("Camera", "camera.fill", .camera)
                        tool("Ask Sip", "sparkles", .askSip)
                    }
                    NavigationLink("Drinks and cups", value: Route.drinks).sipText(.button)
                }
                .padding(.horizontal, SipSpace.margin)
                .padding(.bottom, SipSpace.l)
            }
            .navigationTitle("Add a drink")
            .navigationBarTitleDisplayMode(.inline)
            .sipRoutes()
        }
        // S0301 draws the sheet from about y 320 of 874, so the Other ways row shows without scrolling.
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.fraction(0.685), .large])
        .presentationDragIndicator(.visible)
        // Solid, so the dial and copy never sit on the moving scene (U-08, as D-55).
        .presentationBackground(SipColor.surface)
        .onAppear {
            if presetID == nil { presetID = presets.first?.id; volume = presets.first?.sizeML ?? 250 }
        }
        .accessibilityIdentifier("screen.05")
    }

    /// Logging into a past day lands at noon of that day, so day bucketing puts it there.
    private var dateForLog: Date? {
        guard let key = model.logDayKey, key != model.todayKey else { return nil }
        return model.localNoon(of: key)
    }

    private func tool(_ title: String, _ symbol: String, _ moment: Moment) -> some View {
        Button {
            dismiss()
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                model.moment = moment
            }
        } label: {
            VStack(spacing: SipSpace.xs) {
                Image(systemName: symbol).font(.title3).foregroundStyle(SipColor.action)
                Text(title).font(SipFont.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .foregroundStyle(SipColor.textPrimary)
    }

    private func countsAs(_ counted: Int, _ preset: DrinkPreset) -> String {
        if preset.factorPercent == 0 { return "\(preset.name) does not count toward your goal." }
        return "Counts as \(model.fmt(counted)) of water" + (preset.factorPercent < 100 ? " at \(preset.factorPercent)%" : "")
    }
}

/// S0301: the drawn glass carries a straw and two bubbles. Shapes only, no art.
private struct StrawAndBubbles: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            Capsule().fill(SipColor.textPrimary.opacity(0.08))
                .overlay(Capsule().stroke(.white.opacity(0.9), lineWidth: 1.5))
                .frame(width: 5, height: h * 0.78)
                .rotationEffect(.degrees(-4))
                .position(x: w * 0.24, y: h * 0.42)
            Circle().stroke(.white.opacity(0.85), lineWidth: 1.2).frame(width: 7, height: 7).position(x: w * 0.36, y: h * 0.70)
            Circle().stroke(.white.opacity(0.85), lineWidth: 1.2).frame(width: 5, height: 5).position(x: w * 0.56, y: h * 0.80)
        }
        .accessibilityHidden(true)
    }
}

/// Minus and plus in 10 ml steps, with a selection tick on each 50 ml detent.
struct VolumeStepper: View {
    @Binding var volume: Int
    var range: ClosedRange<Int> = 10...2_000
    var unit: VolumeUnit = .ml

    var body: some View {
        HStack {
            step("minus", "Less", -10)
            Spacer()
            Text(Units.amount(volume, unit))
                .font(.system(.largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
                .foregroundStyle(SipColor.textPrimary)
                .contentTransition(.numericText(value: Double(volume)))
            Spacer()
            step("plus", "More", 10)
        }
        .padding(SipSpace.s)
        .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
        .sensoryFeedback(.selection, trigger: volume) { _, new in new % 50 == 0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Amount")
        .accessibilityValue(Units.spoken(volume, unit))
        .accessibilityAdjustableAction { direction in
            volume = clamp(volume + (direction == .increment ? 50 : -50))
        }
    }

    private func step(_ symbol: String, _ label: String, _ delta: Int) -> some View {
        Button {
            withAnimation(SipMotion.tap) { volume = clamp(volume + delta) }
        } label: {
            Image(systemName: symbol).font(.headline).frame(width: 44, height: 44)
                .background(SipColor.surface, in: .circle)
        }
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private func clamp(_ v: Int) -> Int { min(max(v, range.lowerBound), range.upperBound) }
}

/// 74 Edit a drink: kind, amount, time; recomputes counted, streak and reef.
/// S0302: a title, one grouped card of Drink, Amount, Time and Counts as, then Save changes and Delete drink.
/// Tapping Amount or Time opens its editor in the card; the dial and the glass still follow each other.
struct EditEntrySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entry: DrinkEntry
    @State private var confirmDelete = false
    @State private var open: Field?

    private enum Field { case amount, time }

    init(entry: DrinkEntry) { _entry = State(initialValue: entry) }

    var body: some View {
        let counted = HydrationCatalog.counted(volumeML: entry.volumeML, factorPercent: entry.factorPercent)
        FittedSheet {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                Text("Edit a drink").sipText(.statValue).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    // The row shows the drink as text; tapping it opens the same picker.
                    Menu {
                        Picker("Drink", selection: kindBinding) {
                            ForEach(DrinkKind.allCases) { Label($0.displayName, systemImage: $0.symbolName).tag($0) }
                        }
                    } label: {
                        row("Drink") { Text(entry.kind.displayName).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary) }
                            .contentShape(.rect)
                    }
                    .accessibilityLabel("Drink")
                    .accessibilityValue(entry.kind.displayName)
                    toggleRow("Amount", model.fmt(entry.volumeML), .amount)
                    if open == .amount {
                        // S0302: the glass and the number follow the dial.
                        HStack(spacing: SipSpace.l) {
                            LiveGlass(fraction: min(1, Double(entry.volumeML) / 750)).frame(width: 44, height: 60)
                            Text(model.fmt(entry.volumeML)).sipText(.statValue).monospacedDigit()
                                .contentTransition(.numericText(value: Double(entry.volumeML)))
                                .foregroundStyle(SipColor.textPrimary)
                                .accessibilityHidden(true)
                        }
                        VolumeDial(volume: $entry.volumeML, range: 10...2_000, unit: model.unit).padding(.bottom, SipSpace.s)
                    }
                    toggleRow("Time", timeText, .time)
                    if open == .time {
                        DatePicker("Time", selection: $entry.loggedAt, displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(.wheel).labelsHidden()
                            .frame(maxWidth: .infinity)
                    }
                    row("Counts as") {
                        Text("\(model.fmt(counted)) of water" + (entry.factorPercent == 100 ? "" : " at \(entry.factorPercent)%"))
                            .sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                    }
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                Button("Save changes") {
                    model.update(entry)
                    dismiss()
                }
                .buttonStyle(.sipPrimary)
                .accessibilityIdentifier("74.save")
                Button(role: .destructive) { confirmDelete = true } label: {
                    Text("Delete drink").foregroundStyle(SipColor.dangerText)
                }
                .buttonStyle(.sipSecondary)
                // U-07: the swipe down keeps a button.
                Button("Cancel") { dismiss() }.sipText(.rowTitle).minTapTarget()
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.l)
        }
        .animation(SipMotion.tap, value: open)
        .presentationDragIndicator(.visible)
        .presentationBackground(SipColor.surface)
        .confirmationDialog("Delete this drink?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete drink", role: .destructive) {
                model.delete(entry.id)
                dismiss()
            }
        }
        .accessibilityIdentifier("screen.74")
    }

    private var timeText: String {
        "\(entry.loggedAt.formatted(.dateTime.month(.abbreviated).day())) · \(entry.loggedAt.formatted(date: .omitted, time: .shortened))"
    }

    private func row(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            Text(title).sipText(.body).foregroundStyle(SipColor.textSecondary)
            Spacer(minLength: SipSpace.s)
            value()
        }
        .frame(minHeight: 44)
    }

    private func toggleRow(_ title: String, _ value: String, _ field: Field) -> some View {
        Button { open = open == field ? nil : field } label: {
            row(title) { Text(value).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(open == field ? "Closes the editor" : "Opens the editor")
    }

    /// Changing the kind takes the person's own factor for it, as a new log does; keeping it keeps the stored factor.
    private var kindBinding: Binding<DrinkKind> {
        Binding(get: { entry.kind }, set: { kind in
            entry.kind = kind
            entry.factorPercent = model.profile.presets.first { $0.kind == kind }?.factorPercent ?? kind.defaultFactorPercent
        })
    }
}
