import Charts
import SipCore
import SwiftUI

/// 06 Insights and 79 first-day state. Every figure comes from the ledger (C-02).
struct InsightsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var period: Period = .week
    @State private var query = ""
    @State private var scope: SearchResults.Scope = .week
    /// M-16: columns fill from empty once; Reduce Motion shows them full at once.
    @State private var filled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .background { PlainBackdrop() }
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
            // S0402: empty columns, no fake data.
            VStack(spacing: SipSpace.s) {
                HStack(spacing: 16) {
                    ForEach(0..<7, id: \.self) { _ in WaterColumn(level: 0, corner: 19) }
                }
                .frame(height: 170)
                HStack(spacing: 16) {
                    ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                        Text(["M", "T", "W", "T", "F", "S", "S"][i]).sipText(.caption).foregroundStyle(SipColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .accessibilityHidden(true)
            // S0402: a tinted tile, the title, the line and a full-width button at the page margin.
            VStack(spacing: SipSpace.s) {
                IconTile(symbol: "chart.bar.fill", size: 56)
                    .padding(.bottom, SipSpace.l)
                Text("Your first week starts today").sipText(.sheetTitle).foregroundStyle(SipColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Sip shows your rhythm after day \(SipConfig.minDaysForInsights.value). Keep logging and the columns fill.")
                    .sipText(.body).foregroundStyle(SipColor.textSecondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SipSpace.s)
                Button("Log a glass") { model.moment = .log }.buttonStyle(.sipPrimary).padding(.top, SipSpace.xl)
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.xxl)
        }
        .padding(.top, SipSpace.l)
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

        // S0401's rhythm: 12 to 14 pt between the cards, more air around the columns.
        return VStack(alignment: .leading, spacing: 14) {
            Picker("Period", selection: $period) {
                ForEach(Period.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            // At accessibility sizes the change chip goes under the average, so the number never wraps (TU7.03).
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SipSpace.s))
                : AnyLayout(HStackLayout(alignment: .bottom))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Daily average").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        // Follows the unit setting (4.4): "2.3 L", "81 oz", "10.1 cups".
                        let average = model.fmtLong(summary.averageML).split(separator: " ", maxSplits: 1).map(String.init)
                        Text(average.first ?? "")
                            .sipText(.statHero).foregroundStyle(SipColor.textPrimary).lineLimit(1).minimumScaleFactor(0.5)
                            .contentTransition(.numericText(value: Double(summary.averageML)))
                            .animation(reduceMotion ? nil : SipMotion.rise, value: summary.averageML)
                        Text(average.count > 1 ? average[1] : "").sipText(.heroUnit).foregroundStyle(SipColor.textPrimary)
                    }
                }
                Spacer(minLength: SipSpace.s)
                if let prev = summary.previousAverageML {
                    let delta = summary.averageML - prev
                    let up = delta >= 0
                    Label("\(litres(abs(delta))) \(up ? "more" : "less") than last \(period == .week ? "week" : "month")",
                          systemImage: up ? "arrow.up.right" : "arrow.down.right")
                        .sipText(.tag)
                        .foregroundStyle(up ? SipColor.mintText : SipColor.textSecondary)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(up ? SipColor.success.opacity(0.12) : SipColor.textPrimary.opacity(0.06), in: .capsule)
                        .padding(.bottom, 14)
                }
            }
            .accessibilityElement(children: .combine)
            .padding(.top, 4)

            columns(summary.days, goal: model.goalML)
                .padding(.top, 28)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Daily amounts for the last \(length) days, goal \(litres(model.goalML))")
                .accessibilityValue(summary.days.map { day in
                    let name = Calendar.current.weekdaySymbols[DayBucketing.weekday(of: day.dayKey) - 1]
                    return "\(name) \(litres(day.countedML))\(day.isGoalDay ? ", goal" : "")"
                }.joined(separator: ". "))

            let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SipSpace.m)) : AnyLayout(HStackLayout(spacing: SipSpace.m))
            tiles {
                StatTile(title: "Goal days", value: "\(summary.goalDays) of \(length)", symbol: "target", tint: SipColor.coral)
                StatTile(title: "Streak", value: "\(model.streak) day\(model.streak == 1 ? "" : "s")", symbol: "flame.fill", tint: SipColor.warmth)
            }
            .padding(.top, 8)

            if let dip {
                HStack(spacing: SipSpace.m) {
                    Image(systemName: "moon.stars.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(SipColor.action)
                        .frame(width: 44, height: 44)
                        .background(SipColor.selectedTint, in: .circle)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(hourLabel(dip.startHour)) to \(hourLabel(dip.endHour)) is your dip")
                            .sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                        Text("A glass then evens out your day.").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(SipSpace.l)
                .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
                .accessibilityElement(children: .combine)
            }
            reefBanner(summary.days)
            NavigationLink(value: Route.month) {
                SipRow(symbol: "calendar", title: "This month", subtitle: "Heat map and best streak") {
                    Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                }
                .padding(.horizontal, SipSpace.m)
                .background(SipColor.card, in: .rect(cornerRadius: SipRadius.listCard))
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
            .background(SipColor.card, in: .rect(cornerRadius: SipRadius.listCard))
        }
        .padding(.horizontal, SipSpace.margin)
        .padding(.bottom, 100)
        .accessibilityIdentifier("screen.06")
    }

    /// S0401: a water column per day, a coral dot on goal days, the goal as a dashed line.
    private func columns(_ days: [DayStatus], goal: Int) -> some View {
        let top = Double(max(days.map(\.countedML).max() ?? 0, goal)) * 1.1
        let goalLevel = Double(goal) / top
        return VStack(spacing: SipSpace.s) {
            GeometryReader { g in
                ZStack(alignment: .topLeading) {
                    HStack(alignment: .bottom, spacing: days.count > 7 ? 3 : 16) {
                        ForEach(days, id: \.dayKey) { day in
                            let level = Double(day.countedML) / top
                            let isToday = day.dayKey == model.todayKey
                            // Today is still filling: a lighter column, as S0401 draws it.
                            WaterColumn(level: filled ? level : 0, corner: days.count > 7 ? 4 : 19,
                                        bottom: isToday ? SipColor.accentWater : SipColor.deep)
                                .opacity(isToday ? 0.65 : 1)
                                .overlay(alignment: .top) {
                                    // S0401: the coral dot floats in a small gap above the water.
                                    if day.isGoalDay && days.count <= 7 {
                                        Circle().fill(SipColor.coral).frame(width: 10, height: 10)
                                            .offset(y: g.size.height * (1 - level) - 19)
                                    }
                                }
                        }
                    }
                    Rectangle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .foregroundStyle(SipColor.textSecondary.opacity(0.7))
                        .frame(height: 1)
                        .offset(y: g.size.height * (1 - goalLevel))
                    Text("Goal").sipText(.caption).foregroundStyle(SipColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .offset(y: g.size.height * (1 - goalLevel) - 20)
                }
            }
            .frame(height: 170)
            .onAppear {
                guard !filled else { return }
                if reduceMotion { filled = true } else { withAnimation(.easeOut(duration: 0.7)) { filled = true } }
            }
            if days.count <= 7 {
                HStack(spacing: 16) {
                    ForEach(days, id: \.dayKey) { day in
                        Text(weekdayLetter(day.dayKey))
                            .sipText(.caption)
                            .fontWeight(day.dayKey == model.todayKey ? .heavy : .regular)
                            .foregroundStyle(day.dayKey == model.todayKey ? SipColor.textPrimary : SipColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    /// The reef banner: fish and new coral from this period's ledger, as the reef engine counts them.
    private func reefBanner(_ days: [DayStatus]) -> some View {
        let keys = Set(days.map(\.dayKey))
        let fish = model.entries.filter { keys.contains($0.dayKey) && $0.countedML >= SipConfig.fishMinCountedML.value }.count
        let first = days.first?.dayKey ?? model.todayKey
        let per = SipConfig.coralGoalDaysPerColony.value
        let before = model.history.filter { $0.dayKey < first && $0.isGoalDay }.count
        let through = before + days.filter(\.isGoalDay).count
        let coral = through / per - before / per
        return Button { model.selectedTab = .reef } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("This \(period == .week ? "week" : "month") in the reef").sipText(.caption)
                    Text("\(fish) fish · \(coral) new coral\(coral == 1 ? "" : "s")").sipText(.rowTitle)
                }
                Spacer(minLength: 0)
                ZStack {
                    Image("blue-tang").resizable().scaledToFit().frame(width: 58).offset(x: -16, y: 4)
                    Image("golden-koi").resizable().scaledToFit().frame(width: 44).offset(x: 20, y: -10)
                    Image("clown-fish").resizable().scaledToFit().frame(width: 34).offset(x: 26, y: 16)
                }
                .frame(width: 100, height: 52)
                .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, SipSpace.l).padding(.vertical, 12)
            .background(LinearGradient(colors: [Color(hex: 0x1257C0), Color(hex: 0x0A3F96)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: .rect(cornerRadius: SipRadius.listCard))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens your reef")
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

    private func litres(_ ml: Int) -> String { model.fmtLong(ml) }

    private func hourLabel(_ h: Int) -> String { clock(h * 60) }
}
