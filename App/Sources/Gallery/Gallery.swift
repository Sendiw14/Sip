import SipCore
import SwiftUI

/// The Gallery (upgrade prompt 11.2): every Sip 2.0 screen id is a launch fixture, so `-SipFixture S0203`
/// opens that state, and `-SipGallery <page>` opens a design-system page. Never used by a normal launch.
struct GalleryEntry {
    enum Show {
        case tab(AppTab)
        case moment(Moment)
        case route(Route)
        case onboarding(Int)
        /// Today with the post-log toast.
        case toast
        /// The goal-reached cover.
        case celebration
        /// Today's Day detail.
        case today
        /// Insights with search active.
        case search
        /// Today held in a state only a gesture reaches.
        case todayStill(TodayStill)
        case reefStill(ReefStill)
    }

    enum TodayStill { case pour, dive, edit }
    /// Reef evidence: the swim with no chrome (S0503) and a tapped fish with its tag (M-10).
    enum ReefStill { case swim, tag }

    var fixture = "figmaDay"
    var clock: String?
    var offline = false
    var plus: Bool?
    /// The fixture's data without a duo partner (S0602 draws Duo empty over a day with drinks).
    var solo = false
    /// The pour hint as the pack draws it: true shows it, false hides it; nil keeps the real rule (hidden after
    /// three pours, 7.2), which depends on what earlier runs poured on this simulator.
    var pourHint: Bool?
    let show: Show
    /// Set while the state the id draws does not exist yet; the entry shows the nearest built state.
    var pending: String?
}

@MainActor
enum Gallery {
    static let night = "2026-12-13T21:30:00"
    /// S0207 draws quiet hours ("Quiet until 7 AM"), which start at 22:00.
    static let quietNight = "2026-12-13T22:30:00"

    /// One entry per id of `design/sip2/screens.json`; `GalleryCatalogTests` fails if one is missing.
    static let entries: [String: GalleryEntry] = [
        "S0101": .init(fixture: "fresh", show: .onboarding(0)),
        "S0102": .init(fixture: "fresh", show: .onboarding(1)),
        "S0103": .init(fixture: "fresh", show: .onboarding(2)),
        "S0104": .init(fixture: "fresh", show: .onboarding(3)),
        "S0105": .init(show: .moment(.connectHealth)),
        "S0106": .init(fixture: "fresh", show: .onboarding(5)),
        "S0107": .init(fixture: "fresh", show: .onboarding(4)),
        "S0201": .init(fixture: "newUser", clock: "2026-12-14T07:10:00", pourHint: true, show: .tab(.today)),
        "S0202": .init(pourHint: true, show: .tab(.today)),
        "S0203": .init(show: .todayStill(.pour)),
        "S0204": .init(pourHint: false, show: .toast),
        "S0205": .init(show: .celebration),
        "S0206": .init(show: .todayStill(.dive)),
        "S0207": .init(clock: quietNight, pourHint: true, show: .tab(.today)),
        "S0208": .init(fixture: "heatDay", pourHint: false, show: .tab(.today)),
        "S0209": .init(fixture: "lightDay", pourHint: true, show: .tab(.today)),
        "S0210": .init(offline: true, pourHint: true, show: .tab(.today)),
        "S0301": .init(show: .moment(.log)),
        "S0302": .init(show: .todayStill(.edit)),
        "S0303": .init(show: .moment(.pour)),
        "S0304": .init(show: .moment(.scan)),
        "S0305": .init(show: .moment(.camera)),
        "S0306": .init(show: .moment(.askSip)),
        "S0307": .init(show: .moment(.run)),
        "S0401": .init(show: .tab(.insights)),
        "S0402": .init(fixture: "newUser", show: .tab(.insights)),
        "S0403": .init(show: .today),
        "S0404": .init(show: .route(.month)),
        "S0405": .init(show: .moment(.recap)),
        "S0406": .init(show: .route(.year)),
        "S0407": .init(show: .route(.yearReef)),
        "S0408": .init(show: .moment(.forecast)),
        "S0409": .init(show: .moment(.energy)),
        "S0410": .init(show: .search),
        "S0501": .init(show: .tab(.reef)),
        "S0502": .init(clock: night, show: .tab(.reef)),
        "S0503": .init(show: .reefStill(.swim)),
        "S0504": .init(fixture: "newUser", clock: "2026-12-13T09:41:00", show: .tab(.reef)),
        "S0505": .init(show: .route(.reefdex)),
        "S0506": .init(show: .route(.species("blueTang"))),
        "S0507": .init(show: .route(.themes)),
        "S0601": .init(show: .route(.duo)),
        "S0602": .init(solo: true, show: .route(.duo)),
        "S0603": .init(show: .route(.invite)),
        "S0604": .init(show: .route(.challenges)),
        "S0605": .init(offline: true, show: .route(.duo)),
        "S0606": .init(show: .moment(.splash)),
        "S0607": .init(show: .route(.pearls)),
        "S0701": .init(show: .tab(.you)),
        "S0702": .init(show: .route(.settings)),
        "S0703": .init(show: .route(.goalBody)),
        "S0704": .init(show: .route(.goalExplainer)),
        "S0705": .init(show: .route(.drinkFactors)),
        "S0706": .init(show: .route(.reminders)),
        "S0707": .init(show: .route(.nudgeLimits)),
        "S0708": .init(show: .route(.rhythm)),
        "S0709": .init(show: .route(.drinks)),
        "S0710": .init(show: .route(.editPreset(nil))),
        "S0711": .init(show: .route(.units)),
        "S0712": .init(show: .route(.shortcuts)),
        "S0713": .init(show: .route(.privacy)),
        "S0714": .init(show: .route(.privacyGlance)),
        "S0715": .init(show: .route(.help)),
        "S0801": .init(plus: false, show: .moment(.paywall)),
        "S0802": .init(plus: true, show: .moment(.plusWelcome)),
        "S0803": .init(show: .route(.share(.streak))),
        "S0901": .init(clock: "2026-12-13T20:10:00", show: .moment(.streakRisk)),
        "S0902": .init(fixture: "safety", show: .moment(.safety)),
        "S0903": .init(show: .tab(.today)),
    ]

    /// The entry named by `-SipFixture`, read once at launch.
    static let launch: GalleryEntry? = LaunchOptions.arguments?.string(forKey: "SipFixture").flatMap { entries[$0] }
    /// `-SipGallery <page>`.
    static let page: String? = LaunchOptions.arguments?.string(forKey: "SipGallery")
    /// S0903: the delete sheet held up over Today, as drawn (a person opens it from Privacy and data).
    static var opensDeleteSheet: Bool { fixtureID == "S0903" }
    /// S0303: the drawn tilt state (620 ml, tipped), since the Simulator has no motion data.
    static var pourStill: Bool { fixtureID == "S0303" }
    /// S0306: the drawn line, typed in the field but not sent.
    static var askLine: String { fixtureID == "S0306" ? "a coffee and two glasses of water" : "" }
    /// S0307: the drawn run, 24:10 in.
    static var runElapsed: TimeInterval { fixtureID == "S0307" ? 24 * 60 + 10 : 0 }
    /// S0106 draws the signed-in state; the simulator is not signed in to iCloud, so the Gallery says it is.
    static var cloudPreview: String? { fixtureID == "S0106" ? "Signed in to iCloud." : nil }
    /// S0409 draws "Good" selected; a real check-in starts with no chip selected.
    static var energyLevel: Int? { fixtureID == "S0409" ? 4 : nil }
    private static var fixtureID: String? { LaunchOptions.arguments?.string(forKey: "SipFixture") }

    /// S0503 is a Gallery entry; the tapped-fish still (M-10 evidence) is `-SipReefStill tag` on S0501, since the
    /// Gallery holds only screens.json ids.
    static var reefStill: GalleryEntry.ReefStill? {
        if case .reefStill(let still) = launch?.show { return still }
        if LaunchOptions.arguments?.string(forKey: "SipReefStill") == "tag" { return .tag }
        return nil
    }

    /// S0204 holds the undo toast for its still instead of letting it go after 10 s; `-SipHoldToast YES` does so for a
    /// layout test, which on a busy Mac can take longer than that to read the screen.
    static var holdsToast: Bool {
        if LaunchOptions.arguments?.bool(forKey: "SipHoldToast") == true { return true }
        if case .toast = launch?.show { return true }
        return false
    }

    static var todayStill: GalleryEntry.TodayStill? {
        if case .todayStill(let still) = launch?.show { return still }
        return nil
    }

    static var launchRoute: Route? {
        if case .route(let route) = launch?.show { return route }
        return nil
    }

    static func apply(_ entry: GalleryEntry, to model: AppModel) {
        switch entry.show {
        case .tab(let tab): model.selectedTab = tab
        case .moment(let moment): model.moment = moment
        case .onboarding(let step):
            // S0104 draws Apple Health already allowed.
            model.updateProfile { $0.onboardingStep = step; if step == 3 { $0.healthWrite = true } }
        // S0204: a real 250 ml log, so the level, the number and the toast are the ones a tap leaves.
        case .toast: model.selectedTab = .today; model.log(.water, volumeML: 250)
        case .celebration: model.celebration = Celebration(reachedAt: model.now, countedML: model.goalML, streak: 12)
        case .search:
            model.selectedTab = .insights; model.searchActive = true
            // S0410 draws the results without the keyboard: search stays active, the keyboard is put away.
            Task {
                try? await Task.sleep(for: .seconds(2))
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        case .todayStill: model.selectedTab = .today
        case .reefStill: model.selectedTab = .reef
        case .route, .today: break
        }
    }
}

/// A Gallery route shown as a pushed screen, as it appears after a tap.
struct GalleryRouteHost: View {
    @Environment(AppModel.self) private var model
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            Color.clear.sipRoutes()
        }
        .onAppear {
            // S0710 draws Edit drink for Water, so the Gallery opens the first preset, not a new drink.
            if case .editPreset(nil) = Gallery.launchRoute, LaunchOptions.arguments?.string(forKey: "SipFixture") == "S0710" {
                path = [.editPreset(model.profile.presets.first?.id)]
            } else if let route = Gallery.launchRoute { path = [route] }
            else if case .today = Gallery.launch?.show { path = [.day(model.todayKey)] }
        }
    }
}
