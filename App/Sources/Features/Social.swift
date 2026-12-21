import CoreImage.CIFilterBuiltins
import SipCore
import SwiftUI

// MARK: - 32 Reef themes

/// 32 Reef themes (S0507): a live preview on the shared world above the list; free and Plus as before.
struct ReefThemesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var preview: ReefTheme?

    var body: some View {
        let shown = preview ?? model.profile.reefTheme
        let allowed = Entitlements.themeAllowed(shown, hasPlus: model.hasPlus)
        VStack(alignment: .leading, spacing: SipSpace.l) {
            ScrollView {
                VStack(alignment: .leading, spacing: SipSpace.l) {
                    Text("Reef themes").sipText(.largeTitle).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                    // S0507 shows a mid-water window of the live reef: the scene is laid out at full height and
                    // cropped from about 416 to 666 of the 874 pt frame, so fish and coral tops show, not the sand.
                    GeometryReader { proxy in
                        let k = proxy.size.width / 402
                        SceneView(camera: .garden, lighting: shown.sceneLighting, corals: 1)
                            .frame(width: proxy.size.width, height: 874 * k)
                            .offset(y: -416 * k)
                    }
                        .frame(height: 225)
                        .clipShape(.rect(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.5), lineWidth: 1.5))
                        .overlay(alignment: .topLeading) {
                            Text("Preview").sipText(.tag).foregroundStyle(SipColor.ink)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(.white, in: .capsule).padding(SipSpace.m)
                        }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: shown)
                        .accessibilityElement()
                        .accessibilityLabel("Preview of \(shown.displayName)")
                        .accessibilityIdentifier("32.preview")
                    ListCard(fill: .clear) {
                        ForEach(ReefTheme.allCases, id: \.self) { theme in
                            row(theme, selected: shown == theme)
                        }
                    }
                    .sipGlass(.light, in: .rect(cornerRadius: SipRadius.listCard))
                    .environment(\.colorScheme, .light)
                }
                .padding(.horizontal, SipSpace.floatingMargin)
            }
            Button(allowed ? "Use \(shown.displayName)" : "Unlock with Sip Plus") {
                if allowed { model.updateProfile { $0.reefTheme = shown }; dismiss() } else { model.moment = .paywall }
            }
            .buttonStyle(.sipOnScene)
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, 52)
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

/// S0601, S0602, S0605: two water glasses at their own levels, a pearl between, one primary button.
struct DuoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var splashNote: String?
    @State private var sent = 0

    var body: some View {
        let partners = model.duo.partners
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                if let issue = model.duo.accountIssue {
                    GuidanceBanner(text: issue)
                }
                if let first = partners.first {
                    duo(first, online: model.duo.isOnline && !model.isOffline)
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
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
            .padding(.bottom, SipSpace.xl)
        }
        .background { SkyBackdrop() }
        .glassBackBar()
        .refreshable { await model.duo.refresh() }
        .accessibilityIdentifier(partners.isEmpty ? "screen.81" : (model.duo.isOnline && !model.isOffline ? "screen.28" : "screen.78"))
    }

    private func duo(_ p: Partner, online: Bool) -> some View {
        let name = p.snapshot.displayName
        let shared = PearlEngine.sharedStreak(mine: model.myPercents, theirs: p.history, todayKey: model.todayKey)
        let myML = model.countedToday
        let theirML = p.snapshot.percent * model.goalML / 100
        let featured = ChallengeEngine.all.first { $0.isDuo }
        return VStack(alignment: .leading, spacing: SipSpace.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("You and \(name)").sipText(.largeTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                if online {
                    Label {
                        Text("Shared streak · \(shared) days").foregroundStyle(SipColor.textOnSkySecondary)
                    } icon: {
                        Image(systemName: "flame.fill").foregroundStyle(SipColor.warmth)
                    }
                    .sipText(.footnote)
                        .accessibilityLabel("Shared streak, \(shared) days. Both hit goal and the reef gets a pearl.")
                } else {
                    Label("No connection. Your glasses will reach \(name) later.", systemImage: "wifi.slash")
                        .sipText(.caption).foregroundStyle(SipColor.textPrimary)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .hybridCard(in: .capsule)
                }
            }
            HStack(spacing: SipSpace.m) {
                DuoGlass(name: "You", percent: model.percentToday, detail: "\(model.fmtLong(myML)) today", fish: ["blue-tang", "clown-fish"])
                DuoGlass(name: name, percent: p.snapshot.percent, detail: "\(model.fmtLong(theirML)) today", fish: ["golden-koi", "clown-fish"],
                         dimmed: !online, lastSeen: online ? nil : "Last seen \(model.relative(p.snapshot.updatedAt))")
            }
            .overlay { if !reduceMotion, ReefWorld.frameInterval == nil { SplashRipple(trigger: sent) } }
            NavigationLink(value: Route.pearls) {
                VStack(spacing: 4) {
                    PearlDot(size: 34)
                    Text("\(model.pearlKeys.count) pearls together").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.top, -30)
            .accessibilityLabel("Pearls, \(model.pearlKeys.count) together")
            Group {
                if !online {
                    Text("Splashes wait until you are back online")
                } else if theirML != myML {
                    Text(theirML > myML ? "\(name) is ahead by about \(model.fmt(theirML - myML))"
                                        : "You are ahead by about \(model.fmt(myML - theirML))")
                }
            }
            .sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
            .frame(maxWidth: .infinity)
            Button {
                Task {
                    let ok = await model.duo.sendSplash(to: p)
                    if ok { sent += 1 }
                    splashNote = ok ? "Splash sent." : "You have sent \(SplashLimit.perDay.value) splashes today. Try tomorrow."
                }
            } label: {
                Label("Send a splash", systemImage: "drop.fill")
            }
            .buttonStyle(.sipPrimary)
            .disabled(!online)
            .accessibilityHint("A gentle tap to drink together")
            if let splashNote { Text(splashNote).sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary).frame(maxWidth: .infinity) }
            if !online {
                Button("Try again") { Task { await model.duo.refresh() } }.buttonStyle(.sipSecondary)
            }
            NavigationLink(value: Route.challenges) {
                GlassCard(symbol: "flag.fill",
                          title: featured.map { "This week: \($0.title)" } ?? "Challenges",
                          subtitle: featured.map { "\(model.fmtLong(model.challengeProgress($0))) of \(model.fmtLong($0.target)) together" } ?? "Resets Monday",
                          recipe: .lightSolid)
            }
            .buttonStyle(.plain)
            Text("\(name) sees your percent and streak, never your drinks.")
                .sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            Button("Stop sharing with \(name)", role: .destructive) { Task { await model.duo.remove(p) } }
                .sipText(.footnote).minTapTarget()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: sent)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: SipSpace.l) {
            VStack(alignment: .leading, spacing: SipSpace.s) {
                Text("Hydrate with someone").sipText(.largeTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                Text("Invite one friend. They see your percent and streak, never your drinks.")
                    .sipText(.body).foregroundStyle(SipColor.textOnSkySecondary)
            }
            HStack(spacing: SipSpace.m) {
                DuoGlass(name: "You", percent: model.percentToday, detail: "\(model.fmtLong(model.countedToday)) today", fish: ["blue-tang", "clown-fish"])
                NavigationLink(value: Route.invite) {
                    VStack(spacing: SipSpace.s) {
                        Image(systemName: "plus").font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44).background(SipColor.card, in: .circle)
                        Text("A friend's water").sipText(.footnote)
                    }
                    .foregroundStyle(SipColor.link)
                    .frame(maxWidth: .infinity).frame(height: 250)
                    .background(RoundedRectangle(cornerRadius: 26).strokeBorder(SipColor.link.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            NavigationLink(value: Route.invite) { Label("Invite a friend", systemImage: "person.badge.plus") }
                .buttonStyle(.sipPrimary)
        }
    }
}

/// One Duo glass: a name chip, the percent on the sky part and still water whose level follows the percent.
/// The water is drawn from 10 to 55 percent of the glass, so the text above it stays on the light part (U-08).
private struct DuoGlass: View {
    let name: String
    let percent: Int
    let detail: String
    let fish: [String]
    var dimmed = false
    var lastSeen: String?

    var body: some View {
        // Offline dims the water only; the text keeps its contrast (U-08).
        MiniWater(level: 0.1 + 0.45 * min(1, Double(percent) / 100), fish: fish, corner: 26)
            .opacity(dimmed ? 0.65 : 1)
            .background(SipColor.card.opacity(0.6), in: .rect(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(SipColor.card, lineWidth: 2))
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(String(name.prefix(1))).sipText(.caption).foregroundStyle(SipColor.action)
                            .frame(width: 24, height: 24).background(SipColor.card, in: .circle)
                        Text(name).sipText(.tag).foregroundStyle(SipColor.textPrimary).lineLimit(1)
                    }
                    Text("\(percent)%").sipText(SipTextStyle(size: 40, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
                        .foregroundStyle(SipColor.textPrimary).lineLimit(1).minimumScaleFactor(0.6)
                    Text(detail).sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
            }
            .overlay {
                if let lastSeen {
                    Text(lastSeen).sipText(.caption).foregroundStyle(SipColor.textPrimary)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(SipColor.card, in: .capsule)
                        .padding(.top, 60)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 250)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([name, "\(percent) percent", detail, lastSeen].compactMap { $0 }.joined(separator: ", "))
    }
}

/// M-17: a ripple crosses from your glass to the other when you send a splash. Not drawn under Reduce Motion or Low Power.
private struct SplashRipple: View {
    let trigger: Int

    private struct Frame { var x = 0.25, scale = 0.5, opacity = 0.0 }

    var body: some View {
        GeometryReader { g in
            Circle().stroke(.white, lineWidth: 3)
                .frame(width: 44, height: 44)
                .keyframeAnimator(initialValue: Frame(), trigger: trigger) { ring, f in
                    ring.scaleEffect(f.scale).opacity(f.opacity)
                        .position(x: g.size.width * f.x, y: g.size.height * 0.7)
                } keyframes: { _ in
                    KeyframeTrack(\.x) { CubicKeyframe(0.75, duration: 0.8) }
                    KeyframeTrack(\.scale) { CubicKeyframe(2.4, duration: 0.8) }
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(0.9, duration: 0.12)
                        LinearKeyframe(0, duration: 0.68)
                    }
                }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A pearl drawn with a soft highlight; `angle` moves the highlight as the pearl turns (M-18).
struct PearlDot: View {
    var size: CGFloat
    var angle = 0.0

    var body: some View {
        let light = UnitPoint(x: 0.35 + 0.25 * sin(angle * .pi / 180), y: 0.3)
        Circle()
            .fill(RadialGradient(colors: [.white, Color(hex: 0xE8E2F5), Color(hex: 0xB9AEDB)], center: light,
                                 startRadius: size * 0.02, endRadius: size * 0.75))
            .frame(width: size, height: size)
            .shadow(color: Color(hex: 0xB9AEDB).opacity(0.6), radius: size * 0.15)
            .accessibilityHidden(true)
    }
}

private struct GuidanceBanner: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "icloud.slash").sipText(.footnote)
            .padding(SipSpace.m).frame(maxWidth: .infinity, alignment: .leading)
            .hybridCard(in: .rect(cornerRadius: 14))
    }
}

// MARK: - 29 Invite

/// S0603: the built pairing flow unchanged, on the sky.
struct InviteView: View {
    @Environment(AppModel.self) private var model
    @State private var invite: Invite?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("Hydrate with someone").sipText(.largeTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("Friends see your progress and streak and can splash you a nudge. They never see what you drink.")
                        .sipText(.body).foregroundStyle(SipColor.textOnSkySecondary)
                }
                if let invite {
                    VStack(alignment: .leading, spacing: SipSpace.xs) {
                        Text("Your invite code").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                        HStack {
                            Text(invite.phrase).font(.system(.title, design: .monospaced, weight: .bold)).foregroundStyle(SipColor.textPrimary)
                            Spacer()
                            Button("Copy") { UIPasteboard.general.string = invite.phrase }.sipText(.chip).minTapTarget()
                        }
                        Text("Expires \(model.relative(invite.expires)).").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                    }
                    .padding(SipSpace.l)
                    .hybridCard(in: .rect(cornerRadius: SipRadius.glassCard))
                    if let qr = Self.qr(invite.url.absoluteString) {
                        Image(uiImage: qr).interpolation(.none).resizable().scaledToFit().frame(width: 168, height: 168)
                            .padding(SipSpace.l)
                            .background(.white, in: .rect(cornerRadius: 28))
                            .frame(maxWidth: .infinity).accessibilityLabel("QR code for the invite link")
                    }
                } else if let error {
                    Text(error).sipText(.footnote)
                    Button("Try again") { Task { await make() } }.buttonStyle(.sipSecondary)
                } else {
                    ProgressView("Making your invite…")
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
        }
        .safeAreaInset(edge: .bottom) {
            if let invite {
                ShareLink(item: invite.url, message: Text("Hydrate with me on Sip. Code \(invite.phrase)")) {
                    Label("Share invite link", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.sipPrimary)
                .padding(.horizontal, SipSpace.floatingMargin).padding(.bottom, SipSpace.s)
            }
        }
        .background { SkyBackdrop() }
        .glassBackBar()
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

/// S0604: a featured card on a banner gradient, then challenge rows with Join.
struct ChallengesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let joined = model.profile.challengeWeekKey == model.weekKeyStart ? Set(model.profile.joinedChallengeIDs) : []
        let featured = ChallengeEngine.all.first { $0.isDuo }
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("This week").sipText(.largeTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("Resets Monday").sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                }
                if let featured, let partner = model.duo.partners.first {
                    let progress = model.challengeProgress(featured)
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        Text("FEATURED · WITH \(partner.snapshot.displayName.uppercased())").sipText(.goalLabel)
                        Text(featured.title).sipText(.sheetTitle)
                        Text(featured.detail).sipText(.footnote)
                        ProgressView(value: Double(min(progress, featured.target)), total: Double(featured.target))
                            .tint(.white).accessibilityHidden(true)  // the "x of y" line below reads the same progress
                        Text("\(model.fmtLong(progress)) of \(model.fmtLong(featured.target))").sipText(.rowTitle)
                    }
                    .foregroundStyle(.white)
                    .padding(SipSpace.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [Color(hex: 0x1666D6), Color(hex: 0x0A45A8)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: .rect(cornerRadius: SipRadius.glassCard))
                    .accessibilityElement(children: .combine)
                }
                Text("Pick up a challenge").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                ForEach(ChallengeEngine.all.filter { !$0.isDuo }) { c in
                    let progress = model.challengeProgress(c)
                    let isJoined = joined.contains(c.id)
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.title).sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                                Text(c.detail + (c.prizeSpeciesID.flatMap { id in ReefCatalog.species.first { $0.id == id }?.name }.map { " Prize: \($0)." } ?? ""))
                                    .sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                            }
                            Spacer(minLength: SipSpace.s)
                            Button { join(c.id) } label: {
                                Text(isJoined ? "Joined" : "Join").sipText(.chip)
                                    .foregroundStyle(isJoined ? SipColor.textOnSkySecondary : SipColor.link)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(SipColor.action.opacity(isJoined ? 0.06 : 0.12), in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .disabled(isJoined)
                            .minTapTarget()
                        }
                        if isJoined {
                            ProgressView(value: Double(min(progress, c.target)), total: Double(c.target)).accessibilityHidden(true)  // the "x of y" line below reads the same progress
                            Text("\(min(progress, c.target)) of \(c.target) \(c.unit)").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .hybridCard(in: .rect(cornerRadius: SipRadius.glassCard))
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
            .padding(.bottom, SipSpace.xl)
        }
        .background { SkyBackdrop() }
        .glassBackBar()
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

/// S0607: scene tier on a deep gradient; the newest pearl turns under a finger (M-18) above the season's grid.
struct PearlsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let keys = model.pearlKeys
        let name = model.duo.partners.first?.snapshot.displayName ?? "your duo"
        // A season is the calendar month (61: "Three more this month").
        let season = keys.filter { $0.hasPrefix(String(model.todayKey.prefix(7))) }
        let cells = max(PearlEngine.turtlePearls.value, season.count)
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("Pearls").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
                    Text("One for every day you and \(name) both hit goal. \(season.count) of \(PearlEngine.turtlePearls.value) this season.")
                        .sipText(.body)
                }
                if let newest = keys.last {
                    VStack(spacing: SipSpace.s) {
                        TurningPearl()
                        Text("Pearl \(keys.count) · \(label(newest, long: true))").sipText(.rowTitle)
                        Text("Drag to turn it").sipText(.footnote)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, SipSpace.m)
                }
                Text("This season").sipText(.rowTitle).accessibilityAddTraits(.isHeader)
                // A plain grid (not lazy): at most a dozen cells, and it re-lays out cleanly when text size changes.
                Grid(horizontalSpacing: SipSpace.m, verticalSpacing: SipSpace.l) {
                    ForEach(Array(stride(from: 0, to: cells, by: 4)), id: \.self) { row in
                        GridRow {
                            ForEach(row..<min(row + 4, cells), id: \.self) { i in
                                VStack(spacing: 6) {
                                    if i < season.count {
                                        PearlDot(size: 46)
                                    } else {
                                        Circle().strokeBorder(.white.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                            .frame(width: 46, height: 46)
                                            .overlay { Image(systemName: "questionmark").font(.footnote.weight(.semibold)).opacity(0.7) }
                                    }
                                    if i < season.count {
                                        Text(label(season[i])).sipText(.caption).fixedSize()
                                    } else {
                                        // Keeps locked cells as tall as earned ones without an empty text element.
                                        Color.clear.frame(width: 1, height: 15)
                                    }
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(i < season.count ? "Pearl \(i + 1), \(label(season[i]))" : "Pearl \(i + 1), not earned yet")
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
                let left = PearlEngine.turtlePearls.value - season.count
                Text(left > 0 ? "\(left) more this month unlocks a sea turtle for both reefs." : "A sea turtle joined both reefs.")
                    .sipText(.footnote)
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.top, SipSpace.s)
            .padding(.bottom, SipSpace.xl)
        }
        .background {
            LinearGradient(colors: [Color(hex: 0x14469F), Color(hex: 0x0B2A6B), Color(hex: 0x050B24)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .glassBackBar(.dark)
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("screen.61")
    }

    private func label(_ key: String, long: Bool = false) -> String {
        guard let date = DayBucketing.date(for: key) else { return key }
        return long ? date.formatted(.dateTime.day().month(.wide)) : date.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// M-18: the newest pearl turns under a finger with a moving highlight and keeps a little momentum; a soft tick
/// when it settles. A tap (and Reduce Motion, and VoiceOver's adjust) steps the angle instead.
private struct TurningPearl: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle = 0.0
    @State private var base = 0.0
    @State private var settled = 0

    var body: some View {
        PearlDot(size: 150, angle: angle)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
            .gesture(DragGesture()
                .onChanged { angle = base + $0.translation.width }
                .onEnded { v in
                    let target = angle + (v.predictedEndTranslation.width - v.translation.width) * 0.4
                    base = target
                    withAnimation(.spring(duration: 0.9)) { angle = target } completion: { settled += 1 }
                }, isEnabled: !reduceMotion)
            .onTapGesture { step(30) }
            .sensoryFeedback(.selection, trigger: settled)
            .accessibilityElement()
            .accessibilityLabel("Newest pearl")
            .accessibilityAdjustableAction { step($0 == .increment ? 30 : -30) }
    }

    private func step(_ by: Double) {
        base += by
        if reduceMotion { angle = base; settled += 1 } else {
            withAnimation(.spring(duration: 0.5)) { angle = base } completion: { settled += 1 }
        }
    }
}

// MARK: - 60 Splash received

/// S0606: the avatar, a title, one line and two buttons. A double tap of haptics on receive (M-17).
struct SplashReceivedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var taps = 0

    var body: some View {
        let p = model.duo.partners.first
        let name = p?.snapshot.displayName ?? "Your duo"
        let ahead = max(0, (p?.snapshot.percent ?? 0) * model.goalML / 100 - model.countedToday)
        VStack(spacing: SipSpace.m) {
            Spacer()
            Text(String(name.prefix(1))).scaledFont(28, weight: .bold).foregroundStyle(.white)
                .frame(width: 64, height: 64).background(SipColor.action, in: .circle)
                .accessibilityHidden(true)
            Text("SPLASH").sipText(.goalLabel).foregroundStyle(SipColor.textSecondary)
            Text("\(name) splashed you").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).multilineTextAlignment(.center)
            Text(ahead > 0 ? "\(name) is \(model.fmt(ahead)) ahead. One glass now keeps your shared streak going."
                           : "A glass now keeps your shared streak going.")
                .sipText(.body).multilineTextAlignment(.center).foregroundStyle(SipColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Log a glass back") { model.log(.water, volumeML: model.profile.glassML); dismiss() }.buttonStyle(.sipPrimary)
            if let p {
                Button("Splash back") { Task { _ = await model.duo.sendSplash(to: p); dismiss() } }.buttonStyle(.sipSecondary)
            }
        }
        .padding(SipSpace.xl)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .task {
            taps += 1
            try? await Task.sleep(for: .milliseconds(140))
            taps += 1
        }
        .accessibilityIdentifier("screen.60")
    }
}
