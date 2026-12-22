import CloudKit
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
                    // Kept below the design's last line (D-52, D-95): the circle, + Invite or the Plus line.
                    if partners.count > 1 {
                        SectionHeader(title: "Your circle")
                        ForEach(partners.dropFirst()) { p in
                            SipRow(symbol: "person.crop.circle.fill", title: p.snapshot.displayName,
                                   subtitle: "\(p.snapshot.percent)% · \(p.snapshot.streak) days")
                            StopSharingButton(partner: p)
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
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, -4)
            .padding(.bottom, SipSpace.xl)
        }
        .background { SkyBackdrop() }
        .glassBackBar()
        .refreshable { await refresh() }
        .accessibilityIdentifier(partners.isEmpty ? "screen.81" : (model.duo.isOnline && !model.isOffline ? "screen.28" : "screen.78"))
    }

    /// Publishes too, so what could not go out while offline reaches the partner now.
    private func refresh() async {
        await model.refreshDuo()
    }

    /// Your avatar letter: the first letter of your name, "Y" without one.
    private var myInitial: String { String((model.profile.displayName.first ?? "Y").uppercased()) }

    private func duo(_ p: Partner, online: Bool) -> some View {
        let name = p.snapshot.displayName
        let shared = PearlEngine.sharedStreak(mine: model.myPercents, theirs: p.history, todayKey: model.todayKey)
        let myML = model.countedToday
        let theirML = p.snapshot.percent * model.goalML / 100
        // A friend who has not opened Sip today still has an earlier day's snapshot.
        let isToday = p.snapshot.dayKey == model.todayKey
        let sharing = model.profile.shareWithDuo
        let featured = ChallengeEngine.all.first { $0.isDuo }
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("You and \(name)").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                if online {
                    Label {
                        Text("Shared streak · \(shared) days").foregroundStyle(SipColor.textOnSkySecondary)
                    } icon: {
                        Image(systemName: "flame.fill").foregroundStyle(SipColor.warmth)
                    }
                    .sipText(.footnote)
                        .accessibilityLabel("Shared streak, \(shared) days. Both hit goal and the reef gets a pearl.")
                } else {
                    Label(sharing ? "No connection. Your percent will reach \(name) later." : "No connection", systemImage: "wifi.slash")
                        .sipText(.caption).foregroundStyle(SipColor.textPrimary)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .hybridCard(in: .capsule)
                }
            }
            .padding(.bottom, online ? 22 : 14)
            HStack(alignment: .top, spacing: SipSpace.l) {
                DuoGlass(name: "You", initial: myInitial, percent: model.percentToday, detail: "\(model.fmtLong(myML)) today",
                         art: .mine)
                DuoGlass(name: name, initial: String(name.prefix(1)), percent: p.snapshot.percent, detail: "\(model.fmtLong(theirML)) \(isToday ? "today" : "that day")",
                         art: .theirs, dimmed: !online, lastSeen: online && isToday ? nil : "Last seen \(model.relative(p.snapshot.updatedAt))")
            }
            .overlay { if !reduceMotion, ReefWorld.frameInterval == nil { SplashRipple(trigger: sent) } }
            NavigationLink(value: Route.pearls) {
                VStack(spacing: 6) {
                    PearlDot(size: 40)
                        .padding(3).background(.white.opacity(0.7), in: .circle)
                    Text("\(model.pearlKeys.count) pearls together").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.top, -23)
            .accessibilityLabel("Pearls, \(model.pearlKeys.count) together")
            Group {
                if !online {
                    Text("You can send a splash when you are back online")
                } else if isToday, theirML != myML {
                    Text(theirML > myML ? "\(name) is ahead by about \(model.fmt(theirML - myML))"
                                        : "You are ahead by about \(model.fmt(myML - theirML))")
                }
            }
            .sipText(SipTextStyle(size: 17, weight: .semibold, relativeTo: .headline)).foregroundStyle(SipColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, SipSpace.m)
            VStack(spacing: SipSpace.l) {
                Button {
                    Task {
                        guard SplashLimit.canSend(sentToday: p.splashesSentToday) else {
                            splashNote = "You have sent \(SplashLimit.perDay.value) splashes today. Try tomorrow."
                            return
                        }
                        let ok = await model.duo.sendSplash(to: p)
                        if ok { sent += 1 }
                        splashNote = ok ? "Splash sent. It shows when \(name) next opens Sip." : "The splash was not sent. Try again in a moment."
                    }
                } label: {
                    Label("Send a splash", systemImage: "hand.wave.fill")
                }
                .buttonStyle(.sipPrimary)
                .disabled(!online)
                .accessibilityHint("A gentle tap to drink together")
                if let splashNote {
                    Text(splashNote).sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                NavigationLink(value: Route.challenges) {
                    DuoChallengeCard(title: featured.map { "This week: \($0.title.prefix(1).lowercased())\($0.title.dropFirst())" } ?? "Challenges",
                                     subtitle: featured.map { "\(model.fmtLong(model.challengeProgress($0))) of \(model.fmtLong($0.target)) together" } ?? "Resets Monday")
                }
                .buttonStyle(.plain)
                Text(sharing ? "\(name) sees your name, percent and streak, never your drinks." : "Share with my duo is off in Settings, so \(name) gets nothing new from you.")
                    .sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                // Below the design's last line (D-52, D-95): Try again when offline, and Stop sharing.
                if !online {
                    Button("Try again") { Task { await refresh() } }.buttonStyle(.sipSecondary)
                }
                StopSharingButton(partner: p)
            }
            .padding(.top, 18)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: sent)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: SipSpace.xs) {
                Text("Hydrate with someone").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                Text("Invite one friend. They see your name, percent and streak, never your drinks.")
                    .sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
            }
            .padding(.bottom, SipSpace.s)
            HStack(alignment: .top, spacing: SipSpace.l) {
                DuoGlass(name: "You", initial: myInitial, percent: model.percentToday, detail: "\(model.fmtLong(model.countedToday)) today",
                         art: .mine)
                NavigationLink(value: Route.invite) {
                    VStack(spacing: SipSpace.m) {
                        Image(systemName: "plus").font(.title2.weight(.semibold))
                            .frame(width: 56, height: 56).background(SipColor.selectedTint, in: .circle)
                        Text("A friend's water").sipText(.chip)
                    }
                    .foregroundStyle(SipColor.link)
                    .frame(maxWidth: .infinity, minHeight: DuoGlass.height, maxHeight: .infinity)
                    .background(SipColor.cardSoft.opacity(0.5), in: .rect(cornerRadius: DuoGlass.corner))
                    .background(RoundedRectangle(cornerRadius: DuoGlass.corner).strokeBorder(SipColor.link.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .fixedSize(horizontal: false, vertical: true)
            NavigationLink(value: Route.invite) { Label("Invite a friend", systemImage: "hand.wave.fill") }
                .buttonStyle(.sipPrimary)
                .padding(.top, 44)
        }
    }
}

/// Asks first, because a circle ends for everyone in it (13.2), and says so when it did not work.
private struct StopSharingButton: View {
    let partner: Partner
    @Environment(AppModel.self) private var model
    @State private var asking = false
    @State private var failed = false

    var body: some View {
        let name = partner.snapshot.displayName
        let staying = Set(model.duo.partners.ending(partner.circles).map(\.id))
        let others = model.duo.partners.filter { $0.id != partner.id && !staying.contains($0.id) }.map(\.snapshot.displayName)
        VStack(alignment: .leading, spacing: SipSpace.xs) {
            Button("Stop sharing with \(name)", role: .destructive) { asking = true }
                .sipText(.footnote).foregroundStyle(SipColor.dangerText).minTapTarget()
                .confirmationDialog("Stop sharing with \(name)?", isPresented: $asking, titleVisibility: .visible) {
                    Button("Stop sharing", role: .destructive) { Task { failed = await !model.duo.remove(partner) } }
                } message: {
                    Text((others.isEmpty ? "" : "You share one circle, so sharing with \(others.formatted(.list(type: .and))) ends too. ")
                         + "Neither of you sees the other's percent and streak after this. To share again, send a new invite.")
                }
            if failed {
                Text("That did not work. You are still sharing with \(name). Try again when you are online.")
                    .sipText(.footnote).foregroundStyle(SipColor.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Duo challenge card: a soft card with the flag tile, as S0601 draws it.
private struct DuoChallengeCard: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: SipSpace.m) {
            IconTile(symbol: "flag.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text(title).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary)
                Text(subtitle).sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(SipColor.textOnSkySecondary.opacity(0.6))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(minHeight: 60)
        .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
        .accessibilityElement(children: .combine)
    }
}

/// One Duo glass: an avatar and name, the percent riding just above the water, and still water at the
/// person's level with a little reef (D-95). The water runs from 16 to 74 percent of the glass so the percent stays on
/// the light part above it (U-08); the glass grows with the text, so large type never covers the water.
private struct DuoGlass: View {
    enum Art { case mine, theirs }
    static let height: CGFloat = 382
    static let corner: CGFloat = 36

    let name: String
    let initial: String
    let percent: Int
    let detail: String
    let art: Art
    var dimmed = false
    var lastSeen: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The larger fish of each glass swims where text at accessibility sizes sits, and in low water right behind the amount.
    private var roomForLargeFish: Bool { !typeSize.isAccessibilitySize && waterHeight > 130 }

    private var waterHeight: CGFloat { Self.height * min(max(Double(percent) / 100, 0.16), 0.74) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(initial).sipText(.tag).foregroundStyle(SipColor.action)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)  // stays inside its 26 pt circle
                    .frame(width: 26, height: 26)
                    .background(.white, in: .circle)
                    .overlay(Circle().strokeBorder(SipColor.action.opacity(0.25), lineWidth: 1))
                Text(name).sipText(.tag).foregroundStyle(dimmed ? SipColor.textOnSkySecondary : SipColor.textPrimary).lineLimit(1)
            }
            Spacer(minLength: SipSpace.s)
            Text("\(percent)%").sipText(SipTextStyle(size: 40, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02))
                // On the sky, which is navy in dark appearance: both colours follow it (U-08).
                .foregroundStyle(dimmed ? SipColor.textOnSkySecondary : SipColor.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.bottom, 4)
            VStack(spacing: SipSpace.s) {
                // On the top of the water in ink, not the pack's white: white is under 4.5:1 there, ink 6:1 or better (A2-01).
                Text(detail).sipText(.caption).foregroundStyle(SipColor.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    // Larger text reaches down into the darker water, where ink is hard to read, so it gets its own ground.
                    .padding(typeSize.isAccessibilitySize ? SipSpace.s : 0)
                    .background { if typeSize.isAccessibilitySize { RoundedRectangle(cornerRadius: SipRadius.tag).fill(.white) } }
                if let lastSeen {
                    Text(lastSeen).sipText(.caption).foregroundStyle(SipColor.ink)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.white, in: typeSize.isAccessibilitySize ? AnyShape(.rect(cornerRadius: SipRadius.tag)) : AnyShape(.capsule))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 14)
            .frame(minHeight: waterHeight, alignment: .top)
        }
        .padding(.horizontal, 14).padding(.top, 12)
        .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
        .background(alignment: .bottom) {
            water.frame(height: waterHeight + 6)
        }
        .background(.white.opacity(0.15))
        .clipShape(.rect(cornerRadius: Self.corner))
        .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(.white, lineWidth: 2))
        .shadow(color: Color(hex: 0x061A45).opacity(0.12), radius: 16, y: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, "\(percent) percent", detail, lastSeen].compactMap { $0 }.joined(separator: ", "))
    }

    /// Still water with a wave top, kelp, one coral and the fish, clipped to the water (pack art, U-05).
    private var water: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                WaveFill(level: 1 - 6 / h, amplitude: 3).fill(WaterFill.gradient)
                WaveFill(level: 1 - 6 / h, amplitude: 3).stroke(.white.opacity(0.6), lineWidth: 3)
                Group {
                    switch art {
                    case .mine:
                        Image("kelp").resizable().scaledToFit().frame(height: 150).position(x: w * 0.1, y: h - 75)
                        Image("staghorn-pink").resizable().scaledToFit().frame(width: w * 0.34).position(x: w * 0.78, y: h - w * 0.22)
                        if roomForLargeFish {
                            Image("blue-tang").resizable().scaledToFit().frame(width: w * 0.44).position(x: w * 0.42, y: h * 0.45)
                        }
                        Image("clown-fish").resizable().scaledToFit().frame(width: w * 0.24).position(x: w * 0.24, y: h * 0.73)
                    case .theirs:
                        Image("kelp").resizable().scaledToFit().frame(height: 140).position(x: w * 0.88, y: h - 70)
                        Image("staghorn-gold").resizable().scaledToFit().frame(width: w * 0.34).position(x: w * 0.24, y: h - w * 0.22)
                        Image("moon-jelly").resizable().scaledToFit().frame(width: w * 0.17).position(x: w * 0.73, y: h * 0.22)
                        if roomForLargeFish {
                            Image("golden-koi").resizable().scaledToFit().frame(width: w * 0.5).position(x: w * 0.44, y: h * 0.4)
                        }
                        Image("clown-fish").resizable().scaledToFit().frame(width: w * 0.22).position(x: w * 0.6, y: h * 0.68)
                    }
                }
                .mask(WaveFill(level: 1 - 6 / h, amplitude: 3))
            }
            // Offline: the partner's water and reef fade toward white, the text keeps its contrast (U-08).
            .overlay { if dimmed { Color.white.opacity(0.45) } }
        }
        .accessibilityHidden(true)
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

/// A pearl drawn lavender to white with a soft halo, as S0601 and S0607 draw it; `angle` moves the highlight
/// as the pearl turns (M-18).
struct PearlDot: View {
    var size: CGFloat
    var angle = 0.0
    var halo = true

    var body: some View {
        let light = UnitPoint(x: 0.68 + 0.2 * sin(angle * .pi / 180), y: 0.74)
        Circle()
            .fill(RadialGradient(colors: [.white, Color(hex: 0xE4DCFF), Color(hex: 0xB3A3F7), Color(hex: 0x9C8BF0)], center: light,
                                 startRadius: size * 0.02, endRadius: size * 0.85))
            .frame(width: size, height: size)
            .background {
                if halo {
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xB9AEFF).opacity(0.4), .clear], center: .center,
                                                 startRadius: size * 0.45, endRadius: size * 0.72))
                        .frame(width: size * 1.44, height: size * 1.44)
                }
            }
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
            VStack(alignment: .leading, spacing: SipSpace.xl) {
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    // S0603 breaks the title after "with"; the system would balance it as "Hydrate / with someone".
                    Text("Hydrate with\nsomeone").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("Friends see your name, percent and streak and can send you a splash. They never see what you drink.")
                        .sipText(.body).foregroundStyle(SipColor.textOnSkySecondary)
                }
                .padding(.bottom, 26)
                if let invite {
                    VStack(alignment: .leading, spacing: SipSpace.xs) {
                        Text("Your invite code").sipText(.caption).foregroundStyle(SipColor.textOnSkySecondary)
                        HStack {
                            Text(invite.phrase).sipText(SipTextStyle(size: 30, weight: .heavy, relativeTo: .title))
                                .foregroundStyle(SipColor.textPrimary)
                            Spacer()
                            Button("Copy") { UIPasteboard.general.string = invite.phrase }.sipText(.rowTitle).minTapTarget()
                        }
                        Text("Your friend sees the same code when they open the link. Anyone with the link can join, so send it only to them.").sipText(.micro).foregroundStyle(SipColor.textOnSkySecondary)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 14)
                    .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
                    if let qr = Self.qr(invite.url.absoluteString) {
                        // White in both appearances, so it scans (D-61).
                        Image(uiImage: qr).interpolation(.none).resizable().scaledToFit().frame(width: 170, height: 170)
                            .padding(20)
                            .background(.white, in: .rect(cornerRadius: 28))
                            .shadow(color: Color(hex: 0x061A45).opacity(0.14), radius: 18, y: 8)
                            .frame(maxWidth: .infinity).accessibilityLabel("QR code for the invite link")
                    }
                } else if let error {
                    Text(error).sipText(.footnote)
                    Button("Try again") { Task { await make() } }.buttonStyle(.sipSecondary)
                } else {
                    ProgressView("Making your invite…")
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, -6)
        }
        .safeAreaInset(edge: .bottom) {
            if let invite {
                ShareLink(item: invite.url, message: Text("Hydrate with me on Sip. Code \(invite.phrase)")) {
                    Label("Share invite link", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.sipPrimary)
                .padding(.horizontal, SipSpace.margin).padding(.bottom, 40)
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
            guard await model.finishEndingDuo() else { throw CKError(.networkFailure) }
            invite = try await model.duo.createInvite(inviter: model.profile.displayName.isEmpty ? "a friend" : model.profile.displayName)
            await model.publishDuo()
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
            VStack(alignment: .leading, spacing: SipSpace.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("This week").sipText(.pageTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    Text("Resets Monday").sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary)
                }
                .padding(.bottom, SipSpace.s)
                if let featured, let partner = model.duo.partners.first {
                    let progress = model.challengeProgress(featured)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("FEATURED · WITH \(partner.snapshot.displayName.uppercased())").sipText(.goalLabel).tracking(0.6).opacity(0.9)
                        Text(featured.title).sipText(.sheetTitle)
                        Text(featured.detail.trimmingCharacters(in: CharacterSet(charactersIn: "."))).sipText(.footnote)
                        Capsule().fill(.white.opacity(0.3)).frame(height: 8)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in
                                    Capsule().fill(.white).frame(width: g.size.width * min(1, Double(progress) / Double(max(featured.target, 1))))
                                }
                            }
                            .padding(.top, 12)
                            .accessibilityHidden(true)  // the "x of y" line below reads the same progress
                        Text("\(model.fmtLong(progress)) of \(model.fmtLong(featured.target))").sipText(.rowTitleSmall).padding(.top, 2)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        // Koi and clown fish from the pack art (U-05), behind the text.
                        GeometryReader { g in
                            // Both swim left, as S0604 draws them.
                            Image("golden-koi").resizable().scaledToFit().frame(width: 96).scaleEffect(x: -1).position(x: g.size.width - 76, y: 38)
                            Image("clown-fish").resizable().scaledToFit().frame(width: 36).scaleEffect(x: -1).position(x: g.size.width - 56, y: 89)
                        }
                        .accessibilityHidden(true)
                    }
                    // The pack's top (#2E95EA) gives white 12 pt text 3.2:1; #1668CE gives 5.4:1 (U-08, D-96).
                    .background(LinearGradient(colors: [Color(hex: 0x1668CE), Color(hex: 0x1150B0)], startPoint: .top, endPoint: .bottom),
                                in: .rect(cornerRadius: SipRadius.glassCard))
                    .accessibilityElement(children: .combine)
                }
                Text("Pick up a challenge").sipText(.rowTitle).foregroundStyle(SipColor.textPrimary).accessibilityAddTraits(.isHeader)
                    .padding(.top, SipSpace.s)
                ForEach(ChallengeEngine.all.filter { !$0.isDuo }) { c in
                    let progress = model.challengeProgress(c)
                    let isJoined = joined.contains(c.id)
                    VStack(alignment: .leading, spacing: SipSpace.s) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(c.title).sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                                Text(c.detail + (c.prizeSpeciesID.flatMap { id in ReefCatalog.species.first { $0.id == id }?.name }.map { " Prize: \($0)." } ?? ""))
                                    .sipText(.footnote).foregroundStyle(SipColor.textOnSkySecondary).lineSpacing(3)
                            }
                            Spacer(minLength: SipSpace.l)
                            Button { join(c.id) } label: {
                                Text(isJoined ? "Joined" : "Join").sipText(.chip)
                                    .foregroundStyle(isJoined ? SipColor.textOnSkySecondary : SipColor.link)
                                    .padding(.horizontal, 16).frame(minHeight: 34)
                                    .background(isJoined ? SipColor.action.opacity(0.06) : SipColor.selectedTint, in: .capsule)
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
                    .padding(.horizontal, 16).padding(.vertical, 17)
                    .background(SipColor.cardSoft, in: .rect(cornerRadius: SipRadius.listCard))
                    .padding(.bottom, -2)
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, -6)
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let keys = model.pearlKeys
        let name = model.duo.partners.first?.snapshot.displayName ?? "your duo"
        // A season is the calendar month (61: "Three more this month").
        let season = keys.filter { $0.hasPrefix(String(model.todayKey.prefix(7))) }
        let cells = max(PearlEngine.turtlePearls.value, season.count)
        // Four dates side by side are wider than the screen at accessibility sizes.
        let columns = typeSize.isAccessibilitySize ? 2 : 4
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: SipSpace.s) {
                    Text("Pearls").sipText(.pageTitle).accessibilityAddTraits(.isHeader)
                    Text("One for every day you and \(name) both hit goal. \(season.count) of \(PearlEngine.turtlePearls.value) this season.")
                        .sipText(SipTextStyle(size: 14, weight: .medium, relativeTo: .subheadline))
                }
                if let newest = keys.last {
                    VStack(spacing: SipSpace.s) {
                        TurningPearl()
                        Text("Pearl \(keys.count) · \(label(newest, long: true))").sipText(.rowTitle).padding(.top, 18)
                        Text("Drag to turn it").sipText(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, SipSpace.l)
                }
                Text("This season").sipText(.rowTitle).accessibilityAddTraits(.isHeader)
                // A plain grid (not lazy): at most a dozen cells, and it re-lays out cleanly when text size changes.
                Grid(horizontalSpacing: SipSpace.m, verticalSpacing: 20) {
                    ForEach(Array(stride(from: 0, to: cells, by: columns)), id: \.self) { row in
                        GridRow {
                            ForEach(row..<min(row + columns, cells), id: \.self) { i in
                                VStack(spacing: 6) {
                                    if i < season.count {
                                        PearlDot(size: 54)
                                    } else {
                                        Circle().fill(.white.opacity(0.04))
                                            .overlay(Circle().strokeBorder(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
                                            .frame(width: 54, height: 54)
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
                if typeSize.isAccessibilitySize { turtleLine(left: PearlEngine.turtlePearls.value - season.count) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, SipSpace.xs)
            .padding(.bottom, SipSpace.xl)
        }
        .safeAreaInset(edge: .bottom) {
            // At the foot of the page, as S0607 draws it; at accessibility sizes it would cover the page, so it scrolls.
            if !typeSize.isAccessibilitySize {
                turtleLine(left: PearlEngine.turtlePearls.value - season.count)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, SipSpace.margin).padding(.top, SipSpace.s).padding(.bottom, 18)
                    // The page's own foot colour, so dates scrolling under the line never mix with it.
                    .background(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Color(hex: 0x050B30), location: 0.12)],
                                               startPoint: .top, endPoint: .bottom))
            }
        }
        .background {
            ZStack {
                LinearGradient(colors: [Color(hex: 0x1250B5), Color(hex: 0x0B2A6B), Color(hex: 0x050B30)], startPoint: .top, endPoint: .bottom)
                // Still diagonal light shafts across the top (S0607); decoration only.
                GeometryReader { g in
                    ForEach(0..<4, id: \.self) { i in
                        LinearGradient(colors: [.white.opacity(0.09), .white.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .frame(width: g.size.width * [0.2, 0.12, 0.17, 0.1][i], height: g.size.height * 0.55)
                            .rotationEffect(.degrees(-24), anchor: .top)
                            .position(x: g.size.width * (0.3 + 0.2 * Double(i)), y: g.size.height * 0.26)
                    }
                }
                .blur(radius: 8)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .glassBackBar(.dark)
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("screen.61")
    }

    private func turtleLine(left: Int) -> some View {
        Text(left > 0 ? "\(left) more this month unlocks a sea turtle for both reefs." : "A sea turtle joined both reefs.")
            .sipText(.footnote).foregroundStyle(.white)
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
        PearlDot(size: 130, angle: angle)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0
    @State private var notSent = false
    /// S0606's sheet top sits 380 pt above the bottom edge; the system floats it up and adds its own inset, so 362. It grows with the
    /// text, and accessibility sizes open it full height.
    @ScaledMetric(relativeTo: .body) private var sheetHeight: CGFloat = 362

    var body: some View {
        // Whoever splashed last; the first partner when nobody has.
        let p = model.duo.partners.max { ($0.lastSplash ?? .distantPast) < ($1.lastSplash ?? .distantPast) }
        let name = p?.snapshot.displayName ?? "Your duo"
        let theirPercent = p?.snapshot.dayKey == model.todayKey ? p?.snapshot.percent ?? 0 : 0
        let ahead = max(0, theirPercent * model.goalML / 100 - model.countedToday)
        ScrollView {
            VStack(spacing: 0) {
                Text(String(name.prefix(1))).scaledFont(28, weight: .bold).foregroundStyle(.white)
                    .frame(width: 64, height: 64).background(SipColor.action, in: .circle)
                    .accessibilityHidden(true)
                Text("SPLASH").sipText(.goalLabel).tracking(0.6).foregroundStyle(SipColor.textSecondary).padding(.top, 14)
                Text("\(name) splashed you").sipText(SipTextStyle(size: 26, weight: .bold, relativeTo: .title2)).foregroundStyle(SipColor.textPrimary).multilineTextAlignment(.center)
                    .padding(.top, 12)
                Text(ahead > 0 ? "\(name) is about \(model.fmt(ahead)) ahead. One glass now helps your shared streak."
                               : "A glass now helps your shared streak.")
                    .sipText(.body).multilineTextAlignment(.center).foregroundStyle(SipColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                Button("Log a glass back") { model.log(.water, volumeML: model.profile.glassML); dismiss() }.buttonStyle(.sipPrimary)
                    .padding(.top, 22)
                if let p {
                    Button("Splash back") { Task { if await model.duo.sendSplash(to: p) { dismiss() } else { notSent = true } } }.buttonStyle(.sipSecondary)
                        .padding(.top, SipSpace.m)
                    if notSent {
                        Text(SplashLimit.canSend(sentToday: p.splashesSentToday) ? "The splash was not sent. Try again in a moment."
                             : "You have sent \(SplashLimit.perDay.value) splashes today. Try tomorrow.")
                            .sipText(.footnote).foregroundStyle(SipColor.textSecondary).multilineTextAlignment(.center).padding(.top, SipSpace.s)
                    }
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.top, 36)
            .padding(.bottom, SipSpace.s)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(sheetHeight), .large])
        // Solid, so text never sits on the scene (D-55, U-08).
        .presentationBackground(SipColor.surface)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .task {
            taps += 1
            try? await Task.sleep(for: .milliseconds(140))
            taps += 1
        }
        .accessibilityIdentifier("screen.60")
    }
}
