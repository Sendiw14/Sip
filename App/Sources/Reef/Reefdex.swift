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
            .ignoresSafeArea()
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
    private let columns = Array(repeating: GridItem(.flexible(), spacing: SipSpace.m), count: 3)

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
            .padding(.top, 8)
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
                SpeciesFigure(species: s, found: found, ghost: next != nil, width: 70)
                    .frame(height: 54)
                Text(found || next != nil ? s.name : "?").sipText(.tag)
                    .foregroundStyle(found ? .white : .white.opacity(0.75))
                    .lineLimit(1).minimumScaleFactor(0.75)
                if let left {
                    Text("\(left) goal day\(left == 1 ? "" : "s")").sipText(.footnote).foregroundStyle(.white.opacity(0.75))
                }
            }
            .padding(.vertical, SipSpace.m)
            .frame(maxWidth: .infinity, minHeight: 104)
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
            SpeciesFigure(species: species, found: found, ghost: next != nil, width: 230)
                .frame(height: 170)
                .padding(.top, SipSpace.l)
            VStack(spacing: SipSpace.xs) {
                Text(found || next != nil ? species.name : "Not found yet").sipText(.largeTitle).accessibilityAddTraits(.isHeader)
                Text(found ? "In your reef" : "Not in your reef yet").sipText(.body).opacity(0.9)
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            ListCard {
                row("How to meet it", species.rule.description)
                if let next {
                    Divider()
                    row("Progress", "\(next.progress) of \(next.target)")
                }
            }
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
        .padding(.bottom, SipSpace.l)
        .background { ReefBackdrop() }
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

/// A 44 pt glass circle with one symbol, for back and close over the scene.
struct RoundGlassButton: View {
    let symbol: String
    let label: String
    /// Dark glass on deep water, light glass on the sky.
    var recipe: SipGlass = .dark
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.semibold)).frame(width: 44, height: 44)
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
