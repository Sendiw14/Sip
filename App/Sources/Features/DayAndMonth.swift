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
            VStack(alignment: .leading, spacing: SipSpace.xl) {
                VStack(alignment: .leading, spacing: SipSpace.xs) {
                    Text(dayTitle).font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
                    Text(model.fmt(counted)).font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                    Text("of \(model.fmt(model.goalML))").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
                if entries.isEmpty {
                    EmptyStateView(symbol: "drop", title: "No drinks", message: "Nothing was logged on this day.")
                } else {
                    Chart(entries) { e in
                        BarMark(x: .value("Time", e.loggedAt, unit: .hour), y: .value("Counted", e.countedML))
                            .foregroundStyle(SipColor.accentWater)
                            .cornerRadius(4)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .hour, count: 6)) {
                            AxisValueLabel(format: .dateTime.hour())
                        }
                    }
                    .frame(height: 120)
                    .accessibilityLabel("Drinks through the day")

                    SectionHeader(title: "Timeline")
                    VStack(spacing: 0) {
                        ForEach(entries) { e in
                            Button { editing = e } label: { EntryRow(entry: e) }.buttonStyle(.plain)
                            if e.id != entries.last?.id { Divider().padding(.leading, 48) }
                        }
                    }
                    .padding(.horizontal, SipSpace.m)
                    .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
                }
                if dayKey == model.todayKey {
                    Button("Add a drink") { model.moment = .log }.buttonStyle(.sipSecondary)
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
        .background(SipColor.surface)
        .navigationTitle("Day")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Month", value: Route.month)
            }
        }
        .sheet(item: $editing) { EditEntrySheet(entry: $0) }
        .accessibilityIdentifier("screen.18")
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

        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.xl) {
                VStack(alignment: .leading, spacing: SipSpace.xs) {
                    Text(monthTitle(firstOfMonth)).font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                    Text("\(goalDays) of \(daysSoFar) days on goal so far").font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                }
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                        Text(["M", "T", "W", "T", "F", "S", "S"][i]).font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    }
                    ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 40) }
                    ForEach(monthDays, id: \.dayKey) { day in
                        NavigationLink(value: Route.day(day.dayKey)) { HeatCell(day: day, isToday: day.dayKey == today) }
                            .buttonStyle(.plain)
                    }
                }
                HStack(spacing: SipSpace.s) {
                    Text("Less").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    ForEach(0..<5) { level in
                        RoundedRectangle(cornerRadius: 4).fill(HeatCell.color(level)).frame(width: 18, height: 18)
                    }
                    Text("Goal").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                }
                .accessibilityHidden(true)
                HStack(spacing: SipSpace.m) {
                    StatTile(title: "Average", value: model.fmt(average))
                    StatTile(title: "Best streak", value: "\(best) day\(best == 1 ? "" : "s")")
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, 100)
        }
        .background(SipColor.surface)
        .navigationTitle("Month")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.19")
    }

    private func monthTitle(_ key: String) -> String {
        guard let date = DayBucketing.date(for: key) else { return "" }
        return date.formatted(Date.FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .gmt).month(.wide))
    }
}

struct HeatCell: View {
    let day: DayStatus
    let isToday: Bool

    static func color(_ level: Int) -> Color {
        switch level {
        case 0: SipColor.divider
        case 1: SipColor.accentWater.opacity(0.25)
        case 2: SipColor.accentWater.opacity(0.5)
        case 3: SipColor.accentWater.opacity(0.8)
        default: SipColor.action
        }
    }

    var body: some View {
        let level = InsightsEngine.heatLevel(day)
        let dayNumber = Int(day.dayKey.suffix(2)) ?? 0
        Text("\(dayNumber)")
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(level == 4 ? Color.white : SipColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Self.color(level), in: .rect(cornerRadius: 8))
            .overlay {
                if isToday { RoundedRectangle(cornerRadius: 8).stroke(SipColor.textPrimary, lineWidth: 2) }
            }
            .accessibilityLabel("Day \(dayNumber), \(day.percent) percent of goal")
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var subtitle: String?

    var body: some View {
        SipCard {
            VStack(alignment: .leading, spacing: SipSpace.xs) {
                Text(title).font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                Text(value).font(SipFont.title).foregroundStyle(SipColor.textPrimary)
                    .minimumScaleFactor(0.7).lineLimit(1)
                if let subtitle { Text(subtitle).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
