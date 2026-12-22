import SwiftUI

/// Sip 2.0 buttons (5.5): primary Sip Blue with white Bold 17, height 56, radius 28; secondary soft card with
/// Sip Blue text; on scene white with Sip Blue text; destructive danger. Accent (water with ink) is kept.
struct SipButtonStyle: ButtonStyle {
    enum Kind { case primary, accent, secondary, destructive, onScene }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .sipText(.button)
            .frame(maxWidth: .infinity, minHeight: SipSize.primaryButtonHeight)
            .padding(.horizontal, SipSpace.l)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: SipRadius.primaryButton))
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(SipMotion.tap, value: configuration.isPressed)
            .contentShape(.rect)
    }

    private var foreground: Color {
        switch kind {
        case .primary: .white
        case .accent: SipColor.ink
        case .secondary: SipColor.link
        case .destructive: .white
        case .onScene: SipColor.action
        }
    }

    private var background: Color {
        switch kind {
        case .primary: SipColor.action
        case .accent: SipColor.accentWater
        case .secondary: SipColor.cardSoft
        case .destructive: SipColor.danger
        case .onScene: .white
        }
    }
}

extension ButtonStyle where Self == SipButtonStyle {
    static var sipPrimary: SipButtonStyle { SipButtonStyle(kind: .primary) }
    static var sipAccent: SipButtonStyle { SipButtonStyle(kind: .accent) }
    static var sipSecondary: SipButtonStyle { SipButtonStyle(kind: .secondary) }
    static var sipDestructive: SipButtonStyle { SipButtonStyle(kind: .destructive) }
    static var sipOnScene: SipButtonStyle { SipButtonStyle(kind: .onScene) }
}

/// Chip/Selected (Sip Blue, white text) and Chip/Default (ink at 6 percent). Semibold 14, 36 pt visual height,
/// 44 pt tap target.
struct SipChip: View {
    let title: String
    var subtitle: String?
    var symbol: String?
    let selected: Bool
    /// Fills its grid cell and keeps a short title on one line (size chips).
    var fill = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: SipSpace.s) {
                if let symbol { Image(systemName: symbol) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).sipText(.chip)
                        .lineLimit(fill ? 1 : nil).minimumScaleFactor(fill ? 0.7 : 1)
                    if let subtitle { Text(subtitle).font(.caption).opacity(0.8) }
                }
            }
            .padding(.horizontal, typeSize.isAccessibilitySize ? SipSpace.s : SipSpace.l)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
            .foregroundStyle(selected ? Color.white : SipColor.textPrimary)
            // Opaque: ink at 6 percent failed the audit over the log sheet's tinted background (U1).
            .background(selected ? SipColor.action : SipColor.surfaceRaised, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Stat card, radius 22. Keeps `surfaceRaised`: `cardSoft` lowered the contrast of system bordered buttons on it (U1).
struct SipCard<Content: View>: View {
    var padding: CGFloat = SipSpace.l
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.listCard))
    }
}

/// A 54 pt list row (Sip 2.0 ListRow): icon tile, title, subtitle, trailing value or control.
struct SipRow<Trailing: View>: View {
    let symbol: String
    var tint: Color = SipColor.accentWater
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: SipSpace.m) {
            // The decorative icon gives its width to the text at accessibility sizes.
            if !typeSize.isAccessibilitySize {
                IconTile(symbol: symbol, accent: tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).sipText(.rowTitle).foregroundStyle(SipColor.textPrimary)
                if let subtitle {
                    Text(subtitle).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
            }
            // The text takes what the trailing value leaves; a Spacer here takes half of it and wraps the line early.
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.vertical, 6)
        .frame(minHeight: SipSize.listRowHeight)
        .contentShape(.rect)
    }
}

extension SipRow where Trailing == EmptyView {
    init(symbol: String, tint: Color = SipColor.accentWater, title: String, subtitle: String? = nil) {
        self.init(symbol: symbol, tint: tint, title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// A progress ring that always shows its number too.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 10
    var tint: Color = SipColor.accentWater

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// Streak flame with its number.
struct FlameBadge: View {
    let days: Int
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill").foregroundStyle(SipColor.warmth)
                .symbolEffect(.bounce, value: days)
            Text(days.formatted()).font(.headline.monospacedDigit()).foregroundStyle(SipColor.textPrimary)
                .contentTransition(.numericText(value: Double(days)))
        }
        .padding(.horizontal, SipSpace.m)
        .frame(minHeight: 36)
        .glassEffect(.regular, in: .capsule)
        // A toolbar item still exposed the flame and number with `children: .ignore`; this replaces them outright.
        .accessibilityRepresentation { Text("\(days) day streak") }
        // Toolbar items stop growing with Dynamic Type; a long press shows the large version instead.
        .accessibilityShowsLargeContentViewer()
    }
}

/// Section header in sentence case.
struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title).font(SipFont.sectionHeader).foregroundStyle(SipColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Shared empty state (42, G-07): never a blank screen.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: SipSpace.m) {
            Image(systemName: symbol).scaledFont(40).foregroundStyle(SipColor.accentWater)
                .accessibilityHidden(true)
            Text(title).font(SipFont.title).foregroundStyle(SipColor.textPrimary)
            Text(message).font(SipFont.body).foregroundStyle(SipColor.textSecondary).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.sipPrimary).padding(.top, SipSpace.s)
            }
        }
        .padding(SipSpace.xl)
        .frame(maxWidth: .infinity)
    }
}

/// Health guidance footer, wherever a goal is set.
struct GuidanceNote: View {
    var body: some View {
        Text("General guidance, not medical advice.")
            .font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
    }
}

/// Shows a full-screen layout as designed, and lets it scroll only when it no longer fits (large text sizes).
/// One view tree at every size (no ViewThatFits swap), so text keeps its identity while the size changes.
struct FitOrScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// TU5.03: a section title or note on a plain list, in token colours. The system grey measured "nearly passed".
struct ListNote: View {
    let text: String
    var header = false

    init(_ text: String, header: Bool = false) {
        self.text = text
        self.header = header
    }

    var body: some View {
        Text(text).sipText(.footnote).fontWeight(header ? .semibold : .regular)
            .foregroundStyle(SipColor.textSecondary).textCase(nil)
    }
}

extension Section where Parent == ListNote, Footer == EmptyView, Content: View {
    init(plain title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { ListNote(title, header: true) })
    }
}

extension View {
    /// TU5.03: the plain-tier list template, white cards on the raised page under a large title.
    /// Flat, not the top wash: notes over the wash measured 5.4:1 by pixel but the audit read them as failing.
    /// `titleInPage` goes with a `ListTitle` as the list's first row; `always` on both is for a title too long for one line.
    func plainList(titleInPage: Bool = false, always: Bool = false) -> some View {
        scrollContentBackground(.hidden).background { SipColor.surfaceRaised.ignoresSafeArea() }
            .modifier(PlainListTitle(inPage: titleInPage, always: always))
    }
}

/// The system large title is one line, so a longer one truncates at accessibility sizes. There `ListTitle` shows it.
private struct PlainListTitle: ViewModifier {
    let inPage: Bool
    let always: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        let moved = inPage && (always || typeSize.isAccessibilitySize)
        content.navigationBarTitleDisplayMode(moved ? .inline : .large).toolbar(removing: moved ? .title : nil)
    }
}

/// A page title that wraps, at the top of a plain list. Accessibility sizes only, unless `always`.
struct ListTitle: View {
    let text: String
    @Environment(\.dynamicTypeSize) private var typeSize

    private let always: Bool

    init(_ text: String, always: Bool = false) {
        self.text = text
        self.always = always
    }

    var body: some View {
        if always || typeSize.isAccessibilitySize {
            // A header, not a row: the list clips a row to its rounded card, which cut into the first letters.
            Section {} header: {
                Text(text).font(.largeTitle.bold()).foregroundStyle(SipColor.textPrimary).textCase(nil)
                    .accessibilityAddTraits(.isHeader)
                    .listRowInsets(EdgeInsets())
            }
        }
    }
}
