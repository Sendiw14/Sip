import SipCore
import SwiftUI

/// 18 Day: a time strip and the timeline of a day's drinks. Totals are counted ml (C-06).
struct DayDetailView: View {
    let dayKey: String
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: DrinkEntry?

    var body: some View {
        let entries = model.entries(on: dayKey)
        let counted = model.counted(on: dayKey)
        let total = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dayTitle).sipText(.sectionTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    total {
                        Text(Units.number(counted, model.unit)).sipText(.dayTotal).foregroundStyle(SipColor.textPrimary)
                            .lineLimit(1).minimumScaleFactor(0.5)
                        Text("\(Units.suffix(model.unit)) of \(Units.number(model.goalML, model.unit))").sipText(.rowTitle).foregroundStyle(SipColor.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                if entries.isEmpty {
                    EmptyStateView(symbol: "drop", title: "No drinks", message: "Nothing was logged on this day.")
                } else {
                    stepChart(entries)
                    // S0403: rows without dividers on the soft card.
                    ListCard(fill: SipColor.cardSoft) {
                        ForEach(entries) { e in
                            Button { editing = e } label: { EntryRow(entry: e, style: .compact) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, SipSpace.xl)
            if typeSize.isAccessibilitySize { addButton }
        }
        // S0403: Add a drink sits at the foot of the screen, under the list. At accessibility sizes it would cover the
        // list there, so it follows the last drink.
        .safeAreaInset(edge: .bottom) { if !typeSize.isAccessibilitySize { addButton } }
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .background { PlainBackdrop() }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Month", value: Route.month)
            }
        }
        .sheet(item: $editing) { EditEntrySheet(entry: $0) }
        .accessibilityIdentifier("screen.18")
    }

    @ViewBuilder private var addButton: some View {
        if dayKey == model.todayKey {
            Button("Add a drink") { model.moment = .log }.buttonStyle(.sipPrimary)
                .padding(.horizontal, SipSpace.margin).padding(.bottom, SipSpace.s)
        }
    }

    /// S0403: the counted total stepping up through the day in soft steps, the goal as a dashed line at the
    /// top, a ring at the last sip with a dashed line under it, and the hours under the chart.
    private func stepChart(_ entries: [DrinkEntry]) -> some View {
        let sorted = entries.sorted { $0.loggedAt < $1.loggedAt }
        var running = 0
        let points: [(Date, Int)] = sorted.map { running += $0.countedML; return ($0.loggedAt, running) }
        let cal = Calendar.current
        let first = sorted.first?.loggedAt ?? .now
        let last = sorted.last?.loggedAt ?? first
        let seven = cal.date(bySettingHour: 7, minute: 0, second: 0, of: first) ?? first
        // 7 AM to 7 PM as S0403 draws it, widened to the whole hour when a sip falls outside.
        let start = first < seven ? cal.dateInterval(of: .hour, for: first)?.start ?? first : seven
        let lastHourEnd = cal.dateInterval(of: .hour, for: last)?.end ?? last
        let end = max(cal.date(byAdding: .hour, value: 12, to: start) ?? last, lastHourEnd)
        let mid = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
        let span = max(end.timeIntervalSince(start), 1)
        let top = Double(max(running, model.goalML))
        let steps = points.map { (x: $0.0.timeIntervalSince(start) / span, y: Double($0.1) / top) }
        let endX = last.timeIntervalSince(start) / span
        let level = Double(running) / top
        return VStack(spacing: SipSpace.s) {
            VStack(alignment: .trailing, spacing: 4) {
                Text("Goal").sipText(.micro).foregroundStyle(SipColor.textSecondary)
                GeometryReader { g in
                    let w = g.size.width, h = g.size.height
                    ZStack(alignment: .topLeading) {
                        StepArea(steps: steps)
                            .fill(LinearGradient(stops: [.init(color: SipColor.surfaceAqua, location: 1 - level),
                                                         .init(color: SipColor.deep, location: 1)],
                                                 startPoint: .top, endPoint: .bottom))
                        Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)) }
                            .stroke(SipColor.textSecondary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        Path { p in p.move(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: w, y: h)) }
                            .stroke(SipColor.divider, lineWidth: 1)
                        if !points.isEmpty {
                            Path { p in
                                p.move(to: CGPoint(x: w * endX, y: h * (1 - level)))
                                p.addLine(to: CGPoint(x: w * endX, y: h))
                            }
                            .stroke(SipColor.action, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            Circle().fill(.white).frame(width: 12, height: 12)
                                .overlay(Circle().stroke(SipColor.action, lineWidth: 2.5))
                                .position(x: w * endX, y: h * (1 - level))
                        }
                    }
                }
                .frame(height: 140)
                .drawIn()
            }
            HStack {
                Text(start.formatted(.dateTime.hour()))
                Spacer()
                Text(mid.formatted(.dateTime.hour()))
                Spacer()
                Text(end.formatted(.dateTime.hour()))
            }
            .sipText(.micro).foregroundStyle(SipColor.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drinks through the day")
        .accessibilityValue(points.last.map { "\(model.fmt($0.1)) by \($0.0.formatted(date: .omitted, time: .shortened))" } ?? "")
    }

    private var dayTitle: String {
        guard let date = DayBucketing.date(for: dayKey) else { return dayKey }
        return date.formatted(Date.FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .gmt).weekday(.wide).day().month(.wide))
    }
}

/// S0403's day total: Rounded Heavy 52, between the stat hero and the stat value.
private extension SipTextStyle {
    static let dayTotal = SipTextStyle(size: 52, weight: .heavy, relativeTo: .largeTitle)
}

/// The counted level as soft steps: flat between sips, an S-curve up into each sip, ending at the last sip.
/// Unit coordinates.
private struct StepArea: Shape {
    let steps: [(x: Double, y: Double)]

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: rect.minX + w * min(max(x, 0), 1), y: rect.maxY - h * y) }
        var p = Path()
        p.move(to: pt(0, 0))
        var level = 0.0, prev = pt(0, 0)
        for s in steps {
            let top = pt(s.x, s.y)
            // Each rise takes 12 pt, less when sips are close together.
            let run = min(12, max(top.x - prev.x, 0) / 2)
            let foot = CGPoint(x: top.x - run, y: rect.maxY - h * level)
            p.addLine(to: foot)
            p.addCurve(to: top, control1: CGPoint(x: foot.x + run / 2, y: foot.y), control2: CGPoint(x: top.x - run / 2, y: top.y))
            level = s.y
            prev = top
        }
        p.addLine(to: CGPoint(x: prev.x, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// 19 Month: heat map with five levels, goal-day count, average and best streak from the ledger (C-14).
struct MonthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        let today = model.todayKey
        let parts = today.split(separator: "-").compactMap { Int($0) }
        let firstOfMonth = parts.count == 3 ? "\(parts[0])-\(parts[1] < 10 ? "0" : "")\(parts[1])-01" : today
        let daysSoFar = DayBucketing.days(from: firstOfMonth, to: today) + 1
        let monthDays = InsightsEngine.window(model.history, endingAt: today, length: daysSoFar, goalML: model.goalML)
        let goalDays = monthDays.filter(\.isGoalDay).count
        // Monday-first grid offset.
        let leading = (DayBucketing.weekday(of: firstOfMonth) + 5) % 7
        let average = monthDays.isEmpty ? 0 : monthDays.reduce(0) { $0 + $1.countedML } / monthDays.count
        let best = StreakEngine.longestRun(model.history, where: \.countsForStreak)

        let monthLength = (parts.count == 3 ? DayBucketing.date(for: firstOfMonth).flatMap { Calendar.current.range(of: .day, in: .month, for: $0)?.count } : nil) ?? daysSoFar
        let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.m)) : AnyLayout(HStackLayout(spacing: SipSpace.m))
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(monthTitle(firstOfMonth)).sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("\(goalDays) of \(daysSoFar) days on goal so far").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                }
                // S0404: 42 pt days on a 54 pt row pitch.
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                        Text(["M", "T", "W", "T", "F", "S", "S"][i]).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                            .accessibilityHidden(true)
                    }
                    ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 42) }
                    ForEach(monthDays, id: \.dayKey) { day in
                        NavigationLink(value: Route.day(day.dayKey)) { HeatCell(day: day, isToday: day.dayKey == today) }
                            .buttonStyle(.plain)
                    }
                    // The rest of the month, not reached yet: outlines only.
                    ForEach(max(daysSoFar + 1, 1)...max(monthLength, daysSoFar + 1), id: \.self) { n in
                        if n <= monthLength {
                            Text("\(n)").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                                .lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, 5)
                                .frame(width: 42, height: 42)
                                .overlay(Circle().stroke(SipColor.divider, lineWidth: 1.5))
                                .frame(maxWidth: .infinity)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.top, 10)
                tiles {
                    StatTile(title: "Average", value: model.fmt(average))
                    StatTile(title: "Best streak", value: "\(best) day\(best == 1 ? "" : "s")")
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
        .background { PlainBackdrop() }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.19")
    }

    private func monthTitle(_ key: String) -> String {
        guard let date = DayBucketing.date(for: key) else { return "" }
        return date.formatted(Date.FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .gmt).month(.wide))
    }
}

/// S0404: a day as a small glass filled to its percent; goal days solid Sip Blue, today ringed.
struct HeatCell: View {
    let day: DayStatus
    let isToday: Bool

    var body: some View {
        let dayNumber = Int(day.dayKey.suffix(2)) ?? 0
        let level = min(Double(day.percent) / 100, 1)
        ZStack {
            Circle().fill(SipColor.textPrimary.opacity(0.05))
            if day.isGoalDay {
                Circle().fill(SipColor.action)
            } else if level > 0 {
                // S0404: the water gradient, aqua at the surface to deep at the floor of the cell.
                WaveFill(level: level, amplitude: 1.5)
                    .fill(LinearGradient(colors: [SipColor.surfaceAqua, SipColor.deep], startPoint: .top, endPoint: .bottom))
                    .clipShape(Circle())
            }
            // Ink once the water reaches the number: white on the light water measured under 4.5:1 (D-87).
            Text("\(dayNumber)")
                .font(.caption.weight(.semibold).monospacedDigit())
                // The number shrinks to stay inside its 42 pt circle.
                .lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, 5)
                .foregroundStyle(day.isGoalDay ? Color.white : level >= 0.5 ? SipColor.ink : SipColor.textPrimary)
        }
        .frame(width: 42, height: 42)
        .overlay { if isToday { Circle().stroke(SipColor.textPrimary, lineWidth: 2).padding(-3) } }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
        .accessibilityLabel("Day \(dayNumber), \(day.percent) percent of goal")
    }
}

/// `StatCard` (5.5): card soft, radius 22, label over value, an optional symbol after the value.
struct StatTile: View {
    let title: String
    let value: String
    var subtitle: String?
    var symbol: String?
    var tint: Color = SipColor.action

    var body: some View {
        VStack(alignment: .leading, spacing: SipSpace.xs) {
            Text(title).sipText(.caption).foregroundStyle(SipColor.textSecondary)
            HStack(spacing: 6) {
                Text(value).sipText(.statValue).foregroundStyle(SipColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let symbol { Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(tint).accessibilityHidden(true) }
            }
            if let subtitle { Text(subtitle).sipText(.footnote).foregroundStyle(SipColor.textSecondary) }
        }
        .padding(.horizontal, SipSpace.l).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
        .accessibilityElement(children: .combine)
    }
}
