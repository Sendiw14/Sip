import SipCore
import SwiftUI

extension EnvironmentValues {
    /// The Reef tab's zoom namespace: a Reefdex tile or a fish tag zooms into the species screen (M-10, TU3.04).
    @Entry var reefZoom: Namespace.ID?
    /// Pops the Reef tab back to the reef ("Find it in your reef").
    @Entry var popToReef: (() -> Void)?
}

extension View {
    /// Marks a zoom source when the Reef tab provides a namespace.
    @ViewBuilder func reefZoomSource(_ id: String, _ ns: Namespace.ID?) -> some View {
        if let ns { matchedTransitionSource(id: id, in: ns) } else { self }
    }

    @ViewBuilder func reefZoomDestination(_ id: String, _ ns: Namespace.ID?) -> some View {
        if let ns { navigationTransition(.zoom(sourceID: id, in: ns)) } else { self }
    }
}

/// The deep-water background Reefdex and the species screen share (S0505, S0506): the day reef stops.
struct ReefBackdrop: View {
    var body: some View {
        LinearGradient(stops: zip(SceneLighting.day.reef, SceneLighting.reefStops).map { .init(color: Color($0), location: $1) },
                       startPoint: .top, endPoint: .bottom)
            .overlay { Shafts() }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// Soft light shafts slanting down from the upper right, fading by mid-screen, as S0505 to S0507 draw them `[derived]`.
    private struct Shafts: View {
        var body: some View {
            Canvas { ctx, size in
                let sx = size.width / 402, h = size.height * 0.62
                ctx.addFilter(.blur(radius: 10))
                for (x, w) in [(150.0, 46.0), (235, 70), (330, 54), (420, 80)] {
                    var p = Path()
                    p.move(to: CGPoint(x: x * sx, y: -20))
                    p.addLine(to: CGPoint(x: (x + w) * sx, y: -20))
                    p.addLine(to: CGPoint(x: (x + w - 260) * sx, y: h))
                    p.addLine(to: CGPoint(x: (x - 230) * sx, y: h))
                    p.closeSubpath()
                    ctx.fill(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.22), .white.opacity(0)]),
                                                      startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// A locked species: one large fish silhouette, the same shape for every species, as S0505 draws it.
struct LockedSilhouette: View {
    let width: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let c = Color(hex: 0x0B2A6E).opacity(0.62)
            let midY = size.height / 2
            var tail = Path()
            tail.move(to: CGPoint(x: size.width * 0.24, y: midY))
            tail.addLine(to: CGPoint(x: 0, y: midY - size.height * 0.42))
            tail.addQuadCurve(to: CGPoint(x: 0, y: midY + size.height * 0.42), control: CGPoint(x: size.width * 0.1, y: midY))
            tail.closeSubpath()
            ctx.fill(tail, with: .color(c))
            ctx.fill(Path(ellipseIn: CGRect(x: size.width * 0.16, y: 0, width: size.width * 0.84, height: size.height)), with: .color(c))
        }
        .frame(width: width, height: width * 0.48)
        .accessibilityHidden(true)
    }
}

/// A species as the pack draws it: its art when found (or as the waiting ghost), else the fallback portrait (4.8).
struct SpeciesFigure: View {
    let species: Species
    let found: Bool
    var ghost = false
    let width: CGFloat
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group {
            if found, case .art = ArtRegistry.source(for: species.id), let art = ArtRegistry.species[species.id] {
                layers(art)
            } else if ghost, let art = ArtRegistry.species[species.id] {
                layers(art).opacity(0.35)
            } else {
                SpeciesPortrait(species: species, found: found)
                    .frame(width: width, height: width * 0.6)
                    .opacity(found ? 1 : 0.55)
            }
        }
        .accessibilityHidden(true)
    }

    private func layers(_ art: SpeciesArt) -> some View {
        ZStack {
            ForEach(ArtStore.shared.layers(of: art, width: width, scale: displayScale), id: \.0) { $0.1 }
        }
        .frame(width: width, height: width * art.size.height / art.size.width)
    }
}

/// 31 Reefdex (S0505): every species in a grid of glass tiles. Found ones show their art, the next visitor
/// shows as a ghost with what it needs, the rest stay silhouettes. A tile zooms into its species screen.
struct ReefdexView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.reefZoom) private var zoom
    @Environment(\.dynamicTypeSize) private var typeSize
    /// At accessibility sizes a name needs half the width, and wraps.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: SipSpace.m), count: typeSize.isAccessibilitySize ? 2 : 3)
    }

    var body: some View {
        let reef = model.reef
        let total = ReefCatalog.species.count
        ScrollView {
            VStack(alignment: .leading, spacing: SipSpace.l) {
                VStack(alignment: .leading, spacing: SipSpace.xs) {
                    Text("Reefdex").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
                    Text("\(reef.foundIDs.count) of \(total) found · rare fish visit on streak days").sipText(.footnote)
                        .opacity(0.9)
                }
                .foregroundStyle(.white)
                ProgressView(value: Double(reef.foundIDs.count), total: Double(max(total, 1)))
                    .tint(.white)
                    .accessibilityLabel("\(reef.foundIDs.count) of \(total) found")
                LazyVGrid(columns: columns, spacing: SipSpace.m) {
                    ForEach(ReefCatalog.species) { s in tile(s, reef: reef) }
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, 110)
        }
        .background { ReefBackdrop() }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, alignment: .leading) {
            RoundGlassButton(symbol: "chevron.left", label: "Back") { dismiss() }
                .padding(.horizontal, SipSpace.floatingMargin)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("screen.31")
    }

    private func tile(_ s: Species, reef: ReefState) -> some View {
        let found = reef.foundIDs.contains(s.id)
        let next = reef.nextVisitor.flatMap { $0.species.id == s.id ? $0 : nil }
        let left = next.map { $0.target - $0.progress }
        return NavigationLink(value: Route.species(s.id)) {
            VStack(spacing: 6) {
                Group {
                    if found || next != nil {
                        SpeciesFigure(species: s, found: found, ghost: next != nil, width: 78)
                    } else {
                        LockedSilhouette(width: 76)
                    }
                }
                .frame(height: 64)
                Text(found || next != nil ? s.name : "?").sipText(.tag)
                    .foregroundStyle(found ? .white : .white.opacity(0.75))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.75)
                if let left {
                    Text("\(left) goal day\(left == 1 ? "" : "s")").sipText(.footnote).foregroundStyle(.white.opacity(0.75))
                }
            }
            .multilineTextAlignment(typeSize.isAccessibilitySize ? .center : .leading)
            .padding(.vertical, SipSpace.m)
            .frame(maxWidth: .infinity, minHeight: 122)
            .background(.white.opacity(found ? 0.16 : 0.08), in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.22), lineWidth: 1))
            .reefZoomSource(s.id, zoom)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(found ? s.name : next != nil ? "\(s.name), \(left ?? 0) goal days away" : "Not found yet")
    }
}

/// G-05 species screen (S0506): the species large on deep water, how to meet it, and a way back to the reef.
/// The pack's found date, days seen and usual time are not stored, so they are not shown (D-46).
struct SpeciesDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.popToReef) private var popToReef
    let species: Species
    let found: Bool

    var body: some View {
        let next = model.reef.nextVisitor.flatMap { $0.species.id == species.id ? $0 : nil }
        FitOrScroll {
            VStack(spacing: SipSpace.l) {
                HStack {
                    RoundGlassButton(symbol: "xmark", label: "Close") { dismiss() }
                    Spacer()
                    if found {
                        ShareLink(item: "I found a \(species.name) in my Sip reef.") {
                            Image(systemName: "square.and.arrow.up").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                        }
                        .foregroundStyle(.white)
                        .sipGlass(.dark, in: .circle)
                        .accessibilityLabel("Share")
                    }
                }
                // S0506 draws the portrait about 245 pt wide, centred near a third of the screen.
                SpeciesFigure(species: species, found: found, ghost: next != nil, width: 300)
                    .frame(height: 200)
                    .padding(.top, 66)
                VStack(spacing: SipSpace.xs) {
                    Text(found || next != nil ? species.name : "Not found yet").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
                    Text(found ? "In your reef" : "Not in your reef yet").sipText(.body).opacity(0.9)
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                ListCard(fill: .clear) {
                    row("How to meet it", species.rule.description)
                    if let next {
                        row("Progress", "\(next.progress) of \(next.target)")
                    }
                }
                .sipGlass(.light, in: .rect(cornerRadius: SipRadius.listCard))
                .environment(\.colorScheme, .light)
                Spacer(minLength: 0)
                if found {
                    Button("Find it in your reef") {
                        model.selectedTab = .reef
                        if let popToReef { popToReef() } else { dismiss() }
                    }
                    .buttonStyle(.sipOnScene)
                }
            }
            .padding(.horizontal, SipSpace.floatingMargin)
            .padding(.bottom, 52)
        }
        .background { ReefBackdrop().overlay { Bubbles() } }
        .toolbar(.hidden, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .accessibilityIdentifier("screen.G-05")
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SipSpace.m) {
            Text(title).sipText(.footnote).foregroundStyle(SipColor.textSecondary)
            Spacer()
            Text(value).sipText(.rowTitleSmall).foregroundStyle(SipColor.textPrimary).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, SipSpace.m)
    }
}

/// A few still bubbles from the pack's bubble art around the portrait, where S0506 draws them.
private struct Bubbles: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let sx = proxy.size.width / 402, sy = proxy.size.height / 874
            ForEach(Array([(306.0, 126.0, 12.0), (67, 157, 13), (331, 211, 19), (98, 338, 15), (345, 345, 10)].enumerated()), id: \.offset) { _, b in
                if let image = ArtStore.shared.image("bubble", width: b.2, scale: displayScale) {
                    image.resizable().frame(width: b.2, height: b.2).position(x: b.0 * sx, y: b.1 * sy).opacity(0.8)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A 44 pt glass circle with one symbol, for back and close over the scene.
struct RoundGlassButton: View {
    let symbol: String
    let label: String
    /// Dark glass on deep water, light glass on the sky.
    var recipe: SipGlass = .dark
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // The circle is 44 pt at every text size, so its symbol stops growing before it spills out.
            Image(systemName: symbol).font(.body.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(width: 44, height: 44)
        }
        .foregroundStyle(recipe == .dark ? Color.white : SipColor.ink)
        .sipGlass(recipe, in: .circle)
        .accessibilityLabel(label)
    }
}

/// Hides the system bar on a scene or hybrid page and puts a 44 pt glass back button on top (D-47).
struct GlassBackBar: ViewModifier {
    var recipe: SipGlass
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, alignment: .leading) {
                RoundGlassButton(symbol: "chevron.left", label: "Back", recipe: recipe) { dismiss() }
                    .padding(.horizontal, SipSpace.floatingMargin)
            }
    }
}

extension View {
    func glassBackBar(_ recipe: SipGlass = .light) -> some View { modifier(GlassBackBar(recipe: recipe)) }
}

/// The hybrid tier's sky behind Duo, Invite, Challenges and Share (S0601 to S0605, S0803): pale blue at the top to white.
struct SkyBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // 9.3: hybrid screens follow the scheme; dark is a night sky down to the page colour [derived].
        LinearGradient(stops: scheme == .dark
                       ? [.init(color: Color(hex: 0x14305E), location: 0), .init(color: Color(hex: 0x0E1A33), location: 0.3),
                          .init(color: Color(hex: 0x0B1220), location: 0.6)]
                       : [.init(color: Color(hex: 0xD6ECFF), location: 0), .init(color: Color(hex: 0xEDF5FD), location: 0.38),
                          .init(color: .white, location: 0.62)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// Plain screens (S0401 to S0410): a pale sky wash at the top in light appearance, the plain surface in dark.
struct PlainBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .top) {
            SipColor.surface
            if scheme == .light {
                LinearGradient(colors: [Color(hex: 0xDCEEFF), SipColor.surface], startPoint: .top, endPoint: .bottom)
                    .frame(height: 320)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
