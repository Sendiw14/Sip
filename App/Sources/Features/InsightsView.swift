import Charts
import SipCore
import SwiftUI

/// 06 Insights and 79 first-day state. Every figure comes from the ledger (C-02).
struct InsightsView: View {
    @Environment(AppModel.self) private var model
    @State private var period: Period = .week
    @State private var query = ""
    @State private var scope: SearchResults.Scope = .week

    enum Period: String, CaseIterable { case week = "Week", month = "Month" }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Group {
                if model.searchActive || !query.isEmpty {
                    SearchResults(query: query, scope: scope)
                } else {
                    ScrollView {
                        if model.daysOfData < SipConfig.minDaysForInsights.value {
                            firstWeek
                        } else {
                            content
                        }
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                }
            }
            .background(SipColor.surface)
            .navigationTitle("Insights")
            // Pull down to reveal search (D-16 changed); the search tab is gone.
            .searchable(text: $query, isPresented: $model.searchActive, prompt: "Drinks and notes")
            .searchScopes($scope) {
                ForEach(SearchResults.Scope.allCases, id: \.self) { Text($0.rawValue) }
            }
            .sipRoutes()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: Route.month) { Image(systemName: "calendar") }
                        .accessibilityLabel("Month")
                }
            }
        }
    }

    private var firstWeek: some View {
        VStack(spacing: SipSpace.xl) {
            EmptyStateView(symbol: "chart.bar", title: "Your first week starts today",
                           message: "Sip shows your rhythm after day \(SipConfig.minDaysForInsights.value). Keep logging and the bars fill in.",
                           actionTitle: "Log a glass") { model.moment = .log }
        }
        .padding(.top, SipSpace.xxl)
        .accessibilityIdentifier("screen.79")
    }

    private var content: some View {
        let length = period == .week ? 7 : 30
        let summary = InsightsEngine.summary(model.history, endingAt: model.todayKey, length: length, goalML: model.goalML,
                                             firstKey: model.firstKey, todayKey: model.todayKey)
        let goalLitres = Double(model.goalML) / 1_000
        let dip = InsightsEngine.dip(model.entries.filter { (1...28).contains(DayBucketing.days(from: $0.dayKey, to: model.todayKey)) },
                                     daysOfData: model.daysOfData,
                                     wakeHour: model.profile.reminders.wakeMinutes / 60,
                                     bedHour: model.profile.reminders.quietFromMinutes / 60)

        return VStack(alignment: .leading, spacing: SipSpace.xl) {
            Picker("Period", selection: $period) {
                ForEach(Period.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: SipSpace.xs) {
                Text("Daily average").font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
                Text(litres(summary.averageML)).font(SipFont.largeTitle).foregroundStyle(SipColor.textPrimary)
                if let prev = summary.previousAverageML {
                    let delta = summary.averageML - prev
                    Text("\(delta >= 0 ? "+" : "−")\(litres(abs(delta))) vs last \(period == .week ? "week" : "month")")
                        .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)

            Chart {
                ForEach(summary.days, id: \.dayKey) { day in
                    BarMark(x: .value("Day", day.dayKey), y: .value("Litres", Double(day.countedML) / 1_000))
                        .foregroundStyle(day.isGoalDay ? SipColor.action : SipColor.accentWater.opacity(0.55))
                        .cornerRadius(6)
                }
                RuleMark(y: .value("Goal", goalLitres))
                    .foregroundStyle(SipColor.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Goal").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                    }
            }
            .chartXAxis {
                if period == .week {
                    AxisMarks { value in
                        AxisValueLabel { Text(value.as(String.self).map(weekdayLetter) ?? "") }
                    }
                }
            }
            .frame(height: 200)
            .accessibilityLabel("Daily litres for the last \(length) days, goal \(litres(model.goalML))")

            HStack(spacing: SipSpace.m) {
                StatTile(title: "Goal", value: "\(summary.goalDays) of \(length)", subtitle: "goal days")
                StatTile(title: "Streak", value: "\(model.streak) day\(model.streak == 1 ? "" : "s")", subtitle: "at 80% or more")
            }

            if let dip {
                SipCard {
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        Text("\(hourLabel(dip.startHour)) to \(hourLabel(dip.endHour)) tends to be your dip.")
                            .font(SipFont.headline).foregroundStyle(SipColor.textPrimary)
                        Text("You drink least between \(hourLabel(dip.startHour)) and \(hourLabel(dip.endHour)). A glass then evens out your day.")
                            .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                }
            }
            NavigationLink(value: Route.month) {
                SipRow(symbol: "calendar", title: "This month", subtitle: "Heat map and best streak") {
                    Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
            }
            .buttonStyle(.plain)
            VStack(spacing: 0) {
                link(.recap, "calendar.badge.clock", "Weekly recap", "Your last full week")
                link(.rhythm, "waveform.path.ecg", "Rhythm", "Today's planned sips")
                Button { model.open(.forecast) } label: {
                    SipRow(symbol: "sun.max.fill", tint: SipColor.warmth, title: "Thirst forecast", subtitle: model.hasPlus ? "Hour by hour" : "Sip Plus") {
                        Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                    }
                }
                .buttonStyle(.plain)
                link(.energy, "bolt.fill", "Energy check-in", model.profile.energyCheckIns.count == 1 ? "1 check-in" : "\(model.profile.energyCheckIns.count) check-ins")
                link(.year, "drop.circle.fill", "Your year in water", model.fmtLong(model.totalCountedML))
            }
            .padding(.horizontal, SipSpace.m)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
        }
        .padding(.horizontal, SipSpace.margin)
        .padding(.bottom, 100)
        .accessibilityIdentifier("screen.06")
    }

    private func link(_ route: Route, _ symbol: String, _ title: String, _ subtitle: String) -> some View {
        NavigationLink(value: route) {
            SipRow(symbol: symbol, title: title, subtitle: subtitle) {
                Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func weekdayLetter(_ key: String) -> String {
        ["S", "M", "T", "W", "T", "F", "S"][DayBucketing.weekday(of: key) - 1]
    }

    private func litres(_ ml: Int) -> String {
        "\((Double(ml) / 1_000).formatted(.number.precision(.fractionLength(1)))) L"
    }

    private func hourLabel(_ h: Int) -> String { clock(h * 60) }
}
