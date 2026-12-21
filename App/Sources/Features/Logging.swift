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
                    VolumeDial(volume: $volume, range: 10...2_000)
                    LazyVGrid(columns: columns, spacing: SipSpace.s) {
                        ForEach(SipConfig.sheetSizes.value, id: \.self) { ml in
                            SipPreset(title: model.fmt(ml), selected: volume == ml) { volume = ml }
                        }
                    }
                    Button("Add \(model.fmt(volume)) of \(preset.name.lowercased())") {
                        withAnimation(SipMotion.rise) {
                            _ = model.log(preset.kind, volumeML: volume, at: dateForLog, factorPercent: preset.factorPercent)
                        }
                        model.logDayKey = nil
                        dismiss()
                    }
                    .buttonStyle(.sipPrimary)
                    .accessibilityIdentifier("05.commit")
                    Text("Other ways").sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary).accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, spacing: SipSpace.s) {
                        tool("Pour", "iphone.gen3.radiowaves.left.and.right", .pour)
                        tool("Scan", "camera.viewfinder", .scan)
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
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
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
                Image(systemName: symbol).font(.title3)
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
        .accessibilityValue("\(volume) millilitres")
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
struct EditEntrySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entry: DrinkEntry
    @State private var confirmDelete = false

    init(entry: DrinkEntry) { _entry = State(initialValue: entry) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Drink") {
                    Picker("Drink", selection: kindBinding) {
                        ForEach(DrinkKind.allCases) { Label($0.displayName, systemImage: $0.symbolName).tag($0) }
                    }
                }
                Section("Amount") {
                    // S0302: the glass and the number follow the dial.
                    HStack(spacing: SipSpace.l) {
                        LiveGlass(fraction: min(1, Double(entry.volumeML) / 750)).frame(width: 56, height: 76)
                        Text(model.fmt(entry.volumeML)).sipText(.statHero).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                            .contentTransition(.numericText(value: Double(entry.volumeML)))
                            .foregroundStyle(SipColor.textPrimary)
                            .accessibilityHidden(true)
                    }
                    VolumeDial(volume: $entry.volumeML, range: 10...2_000)
                    DatePicker("Time", selection: $entry.loggedAt, displayedComponents: [.date, .hourAndMinute])
                }
                Section {
                    let counted = HydrationCatalog.counted(volumeML: entry.volumeML, factorPercent: entry.factorPercent)
                    Text("Counts as \(model.fmt(counted)) of water at \(entry.factorPercent)%")
                        .foregroundStyle(SipColor.textOnSkySecondary)
                }
                Section {
                    Button("Delete drink", role: .destructive) { confirmDelete = true }
                }
            }
            .navigationTitle("Edit a drink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save changes") {
                        model.update(entry)
                        dismiss()
                    }
                    .accessibilityIdentifier("74.save")
                }
            }
            .confirmationDialog("Delete this drink?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete drink", role: .destructive) {
                    model.delete(entry.id)
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("screen.74")
    }

    /// Changing the kind resets the factor to that kind's default; keeping it keeps the stored factor.
    private var kindBinding: Binding<DrinkKind> {
        Binding(get: { entry.kind }, set: {
            entry.kind = $0
            entry.factorPercent = $0.defaultFactorPercent
        })
    }
}
