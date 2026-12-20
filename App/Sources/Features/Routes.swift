import SipCore
import SwiftUI

/// Typed routes. Value-based links keep screens that link to each other from nesting view types.
enum Route: Hashable {
    case day(String), month
    case goalExplainer, goalBody, drinkFactors, drinks, editPreset(UUID?)
    case reminders, nudgeLimits, rhythm
    case recap, year, yearReef, share(ShareContent), energy
    case reefdex, species(String), themes, challenges, pearls
    case duo, invite
    case settings, units, shortcuts, privacy, privacyGlance, help, smartBottle, connectHealth
}

enum ShareContent: String, Hashable, CaseIterable, Identifiable {
    case streak, year, reefdex
    var id: String { rawValue }
    var title: String { rawValue == "reefdex" ? "Reefdex" : rawValue.capitalized }
}

extension View {
    func sipRoutes() -> some View {
        navigationDestination(for: Route.self) { route in
            // Every pushed screen hides the tab bar (D-20).
            RouteView(route: route).toolbar(.hidden, for: .tabBar)
        }
    }
}

private struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .day(let key): DayDetailView(dayKey: key)
        case .month: MonthView()
        case .goalExplainer: GoalExplainerView()
        case .goalBody: GoalBodyView()
        case .drinkFactors: DrinkFactorsView()
        case .drinks: DrinksAndCupsView()
        case .editPreset(let id): EditPresetView(presetID: id)
        case .reminders: RemindersView()
        case .nudgeLimits: NudgeLimitsView()
        case .rhythm: RhythmView()
        case .recap: WeeklyRecapView()
        case .year: YearInWaterView()
        case .yearReef: YearInReefView()
        case .share(let content): ShareCardView(initial: content)
        case .energy: EnergyCheckInView()
        case .reefdex: ReefdexView()
        case .species(let id): SpeciesRouteView(id: id)
        case .themes: ReefThemesView()
        case .challenges: ChallengesView()
        case .pearls: PearlsView()
        case .duo: DuoView()
        case .invite: InviteView()
        case .settings: SettingsView()
        case .units: UnitsView()
        case .shortcuts: ShortcutsView()
        case .privacy: PrivacyDataView()
        case .privacyGlance: PrivacyGlanceView()
        case .help: HelpView()
        case .smartBottle: SmartBottleView()
        case .connectHealth: ConnectHealthView()
        }
    }
}
