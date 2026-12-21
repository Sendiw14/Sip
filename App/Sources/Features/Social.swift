import CoreImage.CIFilterBuiltins
import SipCore
import SwiftUI

// MARK: - 32 Reef themes

/// 32 Reef themes (S0507): a live preview on the shared world above the list; free and Plus as before.
struct ReefThemesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var preview: ReefTheme?

    var body: some View {
        let shown = preview ?? model.profile.reefTheme
        let allowed = Entitlements.themeAllowed(shown, hasPlus: model.hasPlus)
        VStack(alignment: .leading, spacing: SipSpace.l) {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Text("Reef themes").sipText(.largeTitle).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                    SceneView(camera: .garden, lighting: shown.sceneLighting, corals: 4)
                        .frame(height: 260)
                        .clipShape(.rect(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.5), lineWidth: 1.5))
                        .overlay(alignment: .topLeading) {
                            Text("Preview").sipText(.tag).foregroundStyle(SipColor.ink)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(.white, in: .capsule).padding(SipSpace.m)
                        }
                        .animation(.easeInOut(duration: 0.4), value: shown)
                        .accessibilityElement()
                        .accessibilityLabel("Preview of \(shown.displayName)")
                        .accessibilityIdentifier("32.preview")
                    ListCard {
                        ForEach(Array(ReefTheme.allCases.enumerated()), id: \.element) { i, theme in
                            if i > 0 { Divider() }
                            row(theme, selected: shown == theme)
                        }
                    }
                    .environment(\.colorScheme, .light)
                }
                .padding(.horizontal, SipSpace.floatingMargin)
                .padding(.top, 8)
            }
            Button(allowed ? "Use \(shown.displayName)" : "Unlock with Sip Plus") {
                if allowed { model.updateProfile { $0.reefTheme = shown }; dismiss() } else { model.moment = .paywall }
            }
            .buttonStyle(.sipOnScene)
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, SipSpace.l)
        }
        .background { ReefBackdrop() }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, alignment: .leading) {
            RoundGlassButton(symbol: "chevron.left", label: "Back") { dismiss() }
                .padding(.horizontal, SipSpace.floatingMargin)
        }
        .accessibilityIdentifier("screen.32")
    }

    private func row(_ theme: ReefTheme, selected: Bool) -> some View {
        Button { preview = theme } label: {
            HStack(spacing: SipSpace.m) {
                Circle().fill(Color(theme.sceneLighting.reef[0])).frame(width: 28, height: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.displayName).sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                    Text(blurb(theme)).sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                }
                Spacer()
                Text(theme == .coral ? "Free" : "Plus").sipText(.footnote).foregroundStyle(SipColor.textSecondary)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? SipColor.link : SipColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// S0507's lines.
    private func blurb(_ t: ReefTheme) -> String {
        switch t {
        case .coral: "Warm water, bright fish"
        case .kelp: "Tall green light"
        case .lagoon: "Shallow and sunlit"
        case .night: "Glow in the dark"
        }
    }
}

extension ReefTheme {
    /// The scene lighting each theme draws with: kelp and lagoon are the derived themes (ND-06).
    var sceneLighting: SceneLighting {
        switch self {
        case .coral: .day
        case .kelp: .kelpForest
        case .lagoon: .lagoon
        case .night: .night
        }
    }
}

struct SpeciesRouteView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.reefZoom) private var zoom
    let id: String
    var body: some View {
        if let s = ReefCatalog.species.first(where: { $0.id == id }) {
            SpeciesDetail(species: s, found: model.reef.foundIDs.contains(id))
                .reefZoomDestination(id, zoom)
        } else {
            ContentUnavailableView("Species not found", systemImage: "fish")
        }
    }
}

// MARK: - 28 Duo, 78 offline, 81 empty

struct DuoView: View {
    @Environment(AppModel.self) private var model
    @State private var splashNote: String?

    var body: some View {
        let partners = model.duo.partners
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                if let issue = model.duo.accountIssue {
                    GuidanceBanner(text: issue)
                }
                if let first = partners.first {
                    if !model.duo.isOnline || model.isOffline { offline(first) } else { duo(first) }
                    if partners.count > 1 {
                        SectionHeader(title: "Your circle")
                        ForEach(partners.dropFirst()) { p in
                            SipRow(symbol: "person.crop.circle.fill", title: p.snapshot.displayName,
                                   subtitle: "\(p.snapshot.percent)% · \(p.snapshot.streak) days")
                        }
                    }
                    if partners.count < Entitlements.circleLimit(hasPlus: model.hasPlus) {
                        NavigationLink("+ Invite", value: Route.invite).buttonStyle(.sipSecondary)
                    } else if !model.hasPlus {
                        Button("A circle of five comes with Sip Plus") { model.moment = .paywall }.buttonStyle(.sipSecondary)
                    }
                } else {
                    empty
                }
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Duo")
        .refreshable { await model.duo.refresh() }
        .accessibilityIdentifier(partners.isEmpty ? "screen.81" : (model.duo.isOnline && !model.isOffline ? "screen.28" : "screen.78"))
    }

    private func duo(_ p: Partner) -> some View {
        let shared = PearlEngine.sharedStreak(mine: model.myPercents, theirs: p.history, todayKey: model.todayKey)
        let myML = model.countedToday
        let theirML = p.snapshot.percent * model.goalML / 100
        return VStack(alignment: .leading, spacing: SipSpace.l) {
            Text("You and \(p.snapshot.displayName)").font(SipFont.largeTitle)
            Text("Shared streak · \(shared) days. Both hit goal and the reef gets a pearl.")
                .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
            HStack(spacing: SipSpace.m) {
                ring(name: "You", percent: model.percentToday, detail: "\(model.fmtLong(myML)) · \(model.percentToday)%")
                ring(name: p.snapshot.displayName, percent: p.snapshot.percent, detail: "\(p.snapshot.percent)%")
            }
            if theirML != myML {
                Text(theirML > myML ? "\(p.snapshot.displayName) is ahead by about \(model.fmt(theirML - myML))"
                                    : "You are ahead by about \(model.fmt(myML - theirML))")
                    .font(SipFont.headline)
            }
            SipCard {
                HStack {
                    Text("Send a splash, a gentle tap to drink together").font(SipFont.footnote)
                    Spacer()
                    Button("Splash") {
                        Task {
                            let ok = await model.duo.sendSplash(to: p)
                            splashNote = ok ? "Splash sent." : "You have sent \(SplashLimit.perDay.value) splashes today. Try tomorrow."
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(SipColor.action)
                }
            }
            if let splashNote { Text(splashNote).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary) }
            NavigationLink(value: Route.pearls) {
                SipRow(symbol: "circle.hexagongrid.fill", title: "Pearls", subtitle: "\(model.pearlKeys.count) together") {
                    Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                }
            }
            .buttonStyle(.plain)
            NavigationLink(value: Route.challenges) {
                SipRow(symbol: "flag.fill", tint: SipColor.warmth, title: "Challenges", subtitle: "Resets Monday") {
                    Image(systemName: "chevron.right").foregroundStyle(SipColor.textSecondary)
                }
            }
            .buttonStyle(.plain)
            Button("Stop sharing with \(p.snapshot.displayName)", role: .destructive) { Task { await model.duo.remove(p) } }
                .font(SipFont.footnote).minTapTarget()
        }
    }

    private func ring(name: String, percent: Int, detail: String) -> some View {
        VStack(spacing: SipSpace.s) {
            ZStack {
                ProgressRing(progress: Double(percent) / 100, lineWidth: 10)
                Text(String(name.prefix(1))).font(SipFont.title).accessibilityHidden(true)
            }
            .frame(width: 96, height: 96)
            Text(name).font(SipFont.headline)
            Text(detail).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func offline(_ p: Partner) -> some View {
        VStack(alignment: .leading, spacing: SipSpace.m) {
            Label("No connection", systemImage: "wifi.slash").font(SipFont.title)
            Text("Your glasses are saved and will reach \(p.snapshot.displayName) later.").font(SipFont.body)
            SipRow(symbol: "person.fill", title: "You \(model.percentToday)%")
            SipRow(symbol: "person.fill", title: "\(p.snapshot.displayName) · last seen \(model.relative(p.snapshot.updatedAt))")
            Text("Splashes wait until you are back online.").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
            Button("Try again") { Task { await model.duo.refresh() } }.buttonStyle(.sipSecondary)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: SipSpace.l) {
            Text("Hydrate with someone").font(SipFont.largeTitle)
            Text("Invite one friend. They see your ring and streak, never your drinks.").font(SipFont.body).foregroundStyle(SipColor.textSecondary)
            NavigationLink("Invite a friend", value: Route.invite).buttonStyle(.sipPrimary)
        }
    }
}

private struct GuidanceBanner: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "icloud.slash").font(SipFont.footnote)
            .padding(SipSpace.m).frame(maxWidth: .infinity, alignment: .leading)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: 14))
    }
}

// MARK: - 29 Invite

struct InviteView: View {
    @Environment(AppModel.self) private var model
    @State private var invite: Invite?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("Hydrate with someone").font(SipFont.largeTitle)
                Text("Friends see your progress ring and can splash you a nudge. They never see what you drink.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                if let invite {
                    SipCard {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("Your invite code").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            HStack {
                                Text(invite.phrase).font(.system(.title, design: .monospaced, weight: .bold))
                                Spacer()
                                Button("Copy") { UIPasteboard.general.string = invite.phrase }
                            }
                            Text("Expires \(model.relative(invite.expires)).").font(SipFont.footnote)
                        }
                    }
                    if let qr = Self.qr(invite.url.absoluteString) {
                        Image(uiImage: qr).interpolation(.none).resizable().scaledToFit().frame(width: 180, height: 180)
                            .frame(maxWidth: .infinity).accessibilityLabel("QR code for the invite link")
                    }
                    ShareLink("Share invite link", item: invite.url, message: Text("Hydrate with me on Sip. Code \(invite.phrase)"))
                        .buttonStyle(.sipPrimary)
                } else if let error {
                    Text(error).font(SipFont.footnote)
                    Button("Try again") { Task { await make() } }.buttonStyle(.sipSecondary)
                } else {
                    ProgressView("Making your invite…")
                }
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Invite")
        .task { await make() }
        .accessibilityIdentifier("screen.29")
    }

    private func make() async {
        error = nil
        do {
            invite = try await model.duo.createInvite(inviter: model.profile.displayName.isEmpty ? "a friend" : model.profile.displayName)
        } catch {
            self.error = model.duo.accountIssue ?? "The invite could not be made. Check you are signed in to iCloud and online."
        }
    }

    static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

// MARK: - 30 Challenges

struct ChallengesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let joined = model.profile.challengeWeekKey == model.weekKeyStart ? Set(model.profile.joinedChallengeIDs) : []
        let featured = ChallengeEngine.all.first { $0.isDuo }
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("Resets Monday").font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                if let featured, let partner = model.duo.partners.first {
                    let progress = model.challengeProgress(featured)
                    SipCard {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            Text("FEATURED · WITH \(partner.snapshot.displayName.uppercased())").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            Text(featured.title).font(SipFont.title)
                            Text(featured.detail).font(SipFont.footnote)
                            ProgressView(value: Double(min(progress, featured.target)), total: Double(featured.target)).accessibilityHidden(true)  // the "x of y" line below reads the same progress
                            Text("\(model.fmtLong(progress)) of \(model.fmtLong(featured.target))").font(SipFont.headline)
                        }
                    }
                }
                SectionHeader(title: "Pick up a challenge")
                ForEach(ChallengeEngine.all.filter { !$0.isDuo }) { c in
                    let progress = model.challengeProgress(c)
                    let isJoined = joined.contains(c.id)
                    SipCard {
                        VStack(alignment: .leading, spacing: SipSpace.s) {
                            HStack {
                                Text(c.title).font(SipFont.headline)
                                Spacer()
                                Button(isJoined ? "Joined" : "Join") { join(c.id) }
                                    .buttonStyle(.bordered).disabled(isJoined)
                            }
                            Text(c.detail + (c.prizeSpeciesID.flatMap { id in ReefCatalog.species.first { $0.id == id }?.name }.map { " Prize: \($0)." } ?? ""))
                                .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                            if isJoined {
                                ProgressView(value: Double(min(progress, c.target)), total: Double(c.target)).accessibilityHidden(true)  // the "x of y" line below reads the same progress
                                Text("\(min(progress, c.target)) of \(c.target) \(c.unit)").font(SipFont.caption)
                            }
                        }
                    }
                }
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("This week")
        .accessibilityIdentifier("screen.30")
    }

    private func join(_ id: String) {
        model.updateProfile { p in
            if p.challengeWeekKey != model.weekKeyStart { p.challengeWeekKey = model.weekKeyStart; p.joinedChallengeIDs = [] }
            p.joinedChallengeIDs.append(id)
        }
    }
}

// MARK: - 61 Pearls

struct PearlsView: View {
    @Environment(AppModel.self) private var model
    @State private var spin = 0.0

    var body: some View {
        let keys = model.pearlKeys
        let name = model.duo.partners.first?.snapshot.displayName ?? "your duo"
        // A season is the calendar month (61: "Three more this month").
        let season = keys.filter { $0.hasPrefix(String(model.todayKey.prefix(7))) }
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                Text("One for every day you and \(name) both hit goal. \(season.count) of \(PearlEngine.turtlePearls.value) this season.")
                    .font(SipFont.body).foregroundStyle(SipColor.textSecondary)
                if let newest = keys.last {
                    SipCard {
                        HStack(spacing: SipSpace.l) {
                            Circle().fill(RadialGradient(colors: [.white, Color(hex: 0xE8E2F5), Color(hex: 0xB9AEDB)], center: .topLeading, startRadius: 2, endRadius: 60))
                                .frame(width: 72, height: 72)
                                .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
                                .gesture(DragGesture().onChanged { spin = $0.translation.width })
                                .accessibilityLabel("Pearl")
                            VStack(alignment: .leading) {
                                Text("NEWEST").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                                Text("Pearl \(keys.count)").font(SipFont.headline)
                                Text(label(newest)).font(SipFont.footnote)
                                Text("Drag to turn it").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
                            }
                        }
                    }
                }
                SectionHeader(title: "This season")
                // A plain grid (not lazy): at most a dozen cells, and it re-lays out cleanly when text size changes.
                Grid(horizontalSpacing: SipSpace.m, verticalSpacing: SipSpace.m) {
                    ForEach(Array(stride(from: 0, to: max(PearlEngine.turtlePearls.value, season.count), by: 4)), id: \.self) { row in
                    GridRow {
                    ForEach(row..<min(row + 4, max(PearlEngine.turtlePearls.value, season.count)), id: \.self) { i in
                        VStack {
                            Circle().fill(i < season.count ? Color(hex: 0xE8E2F5) : SipColor.surfaceRaised).frame(width: 44, height: 44)
                                .overlay { if i >= season.count { Image(systemName: "questionmark").foregroundStyle(SipColor.textSecondary) } }
                            Text(i < season.count ? label(season[i]) : " ").font(SipFont.caption).fixedSize()
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(i < season.count ? "Pearl \(i + 1), \(label(season[i]))" : "Pearl \(i + 1), not earned yet")
                        .frame(maxWidth: .infinity)
                    }
                    }
                    }
                }
                let left = PearlEngine.turtlePearls.value - season.count
                if left > 0 {
                    Text("\(left) more this month unlocks a sea turtle for both reefs.").font(SipFont.footnote)
                } else {
                    Text("A sea turtle joined both reefs.").font(SipFont.footnote)
                }
            }
            .padding(SipSpace.margin)
        }
        .navigationTitle("Pearls")
        .accessibilityIdentifier("screen.61")
    }

    private func label(_ key: String) -> String {
        DayBucketing.date(for: key)?.formatted(.dateTime.day().month(.abbreviated)) ?? key
    }
}

// MARK: - 60 Splash received

struct SplashReceivedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = model.duo.partners.first
        let name = p?.snapshot.displayName ?? "Your duo"
        let ahead = max(0, (p?.snapshot.percent ?? 0) * model.goalML / 100 - model.countedToday)
        VStack(spacing: SipSpace.l) {
            Spacer()
            Text(String(name.prefix(1))).scaledFont(44, weight: .bold).foregroundStyle(.white)
                .frame(width: 96, height: 96).background(SipColor.action, in: .circle)
                .accessibilityHidden(true)
            Text("SPLASH").font(SipFont.caption).foregroundStyle(SipColor.textSecondary)
            Text("\(name) splashed you").font(SipFont.largeTitle)
            Text(ahead > 0 ? "\(name) is \(model.fmt(ahead)) ahead. One glass now keeps your shared streak going."
                           : "A glass now keeps your shared streak going.")
                .font(SipFont.body).multilineTextAlignment(.center).foregroundStyle(SipColor.textSecondary)
            Spacer()
            Button("Log a glass back") { model.log(.water, volumeML: model.profile.glassML); dismiss() }.buttonStyle(.sipPrimary)
            if let p {
                Button("Splash back") { Task { _ = await model.duo.sendSplash(to: p); dismiss() } }.buttonStyle(.sipSecondary)
            }
        }
        .padding(SipSpace.xl)
        .accessibilityIdentifier("screen.60")
    }
}
