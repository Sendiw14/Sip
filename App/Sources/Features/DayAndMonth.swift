import Charts
import SipCore
import SwiftUI

/// 18 Day: a time strip and the timeline of a day's drinks. Totals are counted ml (C-06).
struct DayDetailView: View {
    let dayKey: String
    @Environment(AppModel.self) private var model
    @State private var editing: DrinkEntry?

    var body: some View {
        let entries = model.entries(on: dayKey)
        let counted = model.counted(on: dayKey)
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dayTitle).sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Units.number(counted, model.unit)).sipText(.statHero).foregroundStyle(SipColor.textPrimary)
                        Text("\(Units.suffix(model.unit)) of \(model.fmt(model.goalML))").sipText(.rowTitle).foregroundStyle(SipColor.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                if entries.isEmpty {
                    EmptyStateView(symbol: "drop", title: "No drinks", message: "Nothing was logged on this day.")
                } else {
                    stepChart(entries)
                    ListCard(fill: SipColor.cardSoft) {
                        ForEach(entries) { e in
                            Button { editing = e } label: { EntryRow(entry: e) }.buttonStyle(.plain)
                            if e.id != entries.last?.id { Divider().padding(.leading, 48) }
                        }
                    }
                }
                if dayKey == model.todayKey {
                    Button("Add a drink") { model.moment = .log }.buttonStyle(.sipPrimary)
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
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

    /// S0403: the counted total stepping up through the day, the goal as a dashed line, a dot at the latest sip.
    private func stepChart(_ entries: [DrinkEntry]) -> some View {
        let sorted = entries.sorted { $0.loggedAt < $1.loggedAt }
        var running = 0
        let points: [(Date, Int)] = sorted.map { running += $0.countedML; return ($0.loggedAt, running) }
        let cal = Calendar.current
        let first = sorted.first?.loggedAt ?? .now
        let seven = cal.date(bySettingHour: 7, minute: 0, second: 0, of: first) ?? first
        // 7 AM to 7 PM as S0403 draws it, widened when a sip falls outside.
        let start = min(seven, cal.date(byAdding: .hour, value: -1, to: first) ?? first)
        let end = max(cal.date(byAdding: .hour, value: 12, to: seven) ?? first,
                      cal.date(byAdding: .hour, value: 1, to: sorted.last?.loggedAt ?? first) ?? first)
        let marks = [start, cal.date(byAdding: .second, value: Int(end.timeIntervalSince(start) / 2), to: start) ?? start, end]
        let top = Double(max(running, model.goalML)) * 1.08
        return Chart {
            AreaMark(x: .value("Time", start), y: .value("Counted", 0))
                .interpolationMethod(.stepEnd)
                .foregroundStyle(WaterFill.gradient)
            ForEach(Array(points.enumerated()), id: \.offset) { _, p in
                AreaMark(x: .value("Time", p.0), y: .value("Counted", p.1))
                    .interpolationMethod(.stepEnd)
                    .foregroundStyle(WaterFill.gradient)
            }
            RuleMark(y: .value("Goal", model.goalML))
                .foregroundStyle(SipColor.textSecondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .annotation(position: .top, alignment: .trailing) {
                    Text("Goal").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                }
            if let last = points.last {
                PointMark(x: .value("Time", last.0), y: .value("Counted", last.1))
                    .symbolSize(60)
                    .foregroundStyle(.white)
                    .annotation(position: .overlay) { Circle().stroke(SipColor.action, lineWidth: 2.5).frame(width: 10, height: 10) }
            }
        }
        .chartYScale(domain: 0...top)
        .chartXScale(domain: start...end)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: marks) { AxisValueLabel(format: .dateTime.hour(), anchor: .top) }
        }
        .frame(height: 150)
        .drawIn()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drinks through the day")
        .accessibilityValue(points.last.map { "\(model.fmt($0.1)) by \($0.0.formatted(date: .omitted, time: .shortened))" } ?? "")
    }

    private var dayTitle: String {
        guard let date = DayBucketing.date(for: dayKey) else { return dayKey }
        return date.formatted(Date.FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .gmt).weekday(.wide).day().month(.wide))
    }
}

/// 19 Month: heat map with five levels, goal-day count, average and best streak from the ledger (C-14).
struct MonthView: View {
    @Environment(AppModel.self) private var model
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
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(monthTitle(firstOfMonth)).sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("\(goalDays) of \(daysSoFar) days on goal so far").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                        Text(["M", "T", "W", "T", "F", "S", "S"][i]).sipText(.caption).foregroundStyle(SipColor.textPrimary)
                            .accessibilityHidden(true)
                    }
                    ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 40) }
                    ForEach(monthDays, id: \.dayKey) { day in
                        NavigationLink(value: Route.day(day.dayKey)) { HeatCell(day: day, isToday: day.dayKey == today) }
                            .buttonStyle(.plain)
                    }
                    // The rest of the month, not reached yet: outlines only.
                    ForEach(max(daysSoFar + 1, 1)...max(monthLength, daysSoFar + 1), id: \.self) { n in
                        if n <= monthLength {
                            Text("\(n)").sipText(.caption).foregroundStyle(SipColor.textPrimary)
                                .frame(width: 40, height: 40)
                                .overlay(Circle().stroke(SipColor.divider, lineWidth: 1.5))
                                .frame(maxWidth: .infinity)
                                .accessibilityHidden(true)
                        }
                    }
                }
                HStack(spacing: SipSpace.s) {
                    StatTile(title: "Average", value: model.fmt(average))
                    StatTile(title: "Best streak", value: "\(best) day\(best == 1 ? "" : "s")")
                }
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
                WaveFill(level: level, amplitude: 1.5).fill(SipColor.accentWater.opacity(0.45)).clipShape(Circle())
            }
            Text("\(dayNumber)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(day.isGoalDay ? Color.white : SipColor.textPrimary)
        }
        .frame(width: 40, height: 40)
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
