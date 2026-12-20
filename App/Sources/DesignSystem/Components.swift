import SwiftUI

/// Button/Primary: Sip Blue with white text. Button/Accent: Water with Ink text.
struct SipButtonStyle: ButtonStyle {
    enum Kind { case primary, accent, secondary, destructive }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, SipSpace.l)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: SipRadius.button))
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
        }
    }

    private var background: Color {
        switch kind {
        case .primary: SipColor.action
        case .accent: SipColor.accentWater
        case .secondary: SipColor.surfaceRaised
        case .destructive: SipColor.danger
        }
    }
}

extension ButtonStyle where Self == SipButtonStyle {
    static var sipPrimary: SipButtonStyle { SipButtonStyle(kind: .primary) }
    static var sipAccent: SipButtonStyle { SipButtonStyle(kind: .accent) }
    static var sipSecondary: SipButtonStyle { SipButtonStyle(kind: .secondary) }
}

/// Chip/Selected and Chip/Default.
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
                    Text(title).font(.subheadline.weight(.semibold))
                        .lineLimit(fill ? 1 : nil).minimumScaleFactor(fill ? 0.7 : 1)
                    if let subtitle { Text(subtitle).font(.caption).opacity(0.8) }
                }
            }
            .padding(.horizontal, typeSize.isAccessibilitySize ? SipSpace.s : SipSpace.l)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 44)
            .foregroundStyle(selected ? Color.white : SipColor.textPrimary)
            .background(selected ? SipColor.action : SipColor.surfaceRaised, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Flat card surface (Stat card).
struct SipCard<Content: View>: View {
    var padding: CGFloat = SipSpace.l
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SipColor.surfaceRaised, in: .rect(cornerRadius: SipRadius.card))
    }
}

/// A 52 pt list row with a tinted leading icon.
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
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.15), in: .rect(cornerRadius: 10))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(SipFont.row).foregroundStyle(SipColor.textPrimary)
                if let subtitle {
                    Text(subtitle).font(SipFont.footnote).foregroundStyle(SipColor.textSecondary)
                }
            }
            Spacer(minLength: SipSpace.s)
            trailing
        }
        .frame(minHeight: 52)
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
