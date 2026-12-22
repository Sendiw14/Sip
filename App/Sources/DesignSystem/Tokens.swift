import SipCore
import SwiftUI
import UIKit

/// Semantic colours. Light values are Sip 2.0 `[Figma2]` (upgrade prompt 5.1, design/sip2/tokens.json);
/// dark values keep the existing ones, and new tokens use the upgrade prompt's 9.3 sample values (D-24).
enum SipColor {
    static let textPrimary = dynamic(0x0B1220, 0xF4F7FB)
    /// Kept at the first build's value: ink at 62 percent (#686C75) failed the audit on glass and grouped footers (U1).
    static let textSecondary = dynamic(0x5B6472, 0xA6B0C0)
    /// Secondary text on the hybrid tier's sky, a step darker so it clears 4.5 to 1 over the light blue (U-08).
    static let textOnSky = Color(hex: 0x46505E)
    /// 9.3: secondary text on a hybrid sky that follows the scheme; light keeps textOnSky for its contrast on the sky top.
    static let textOnSkySecondary = dynamic(0x46505E, 0xA6B0C0)
    static let surface = dynamic(0xFFFFFF, 0x050912)
    static let surfaceRaised = dynamic(0xF4F8FD, 0x171C29)
    static let divider = dynamic(0xE6EDF6, 0x2A3243)
    /// Fill for primary buttons; white text on it is 6.39:1 (B-01).
    static let action = dynamic(0x0B57D0, 0x0B57D0)
    /// Link and tinted text.
    static let link = dynamic(0x0B57D0, 0x7DB3FF)
    /// Water (#2496F0): water art, charts and accent buttons; only Ink text on it (B-02).
    static let accentWater = dynamic(0x2496F0, 0x2496F0)
    /// Mint, Coral and Sun are for icons, rings and 24 pt+ text only (B-03).
    static let success = dynamic(0x1AA873, 0x2BC48A)
    /// Destructive actions only. White on it is 4.4:1, so only bold text of 17 pt and up (large text).
    static let danger = dynamic(0xE0334E, 0xE0334E)  // dark was #FF6F80: white on it measured 2.68:1
    /// Red words on a card or page: 5.5:1 in light, 6.3:1 in dark. The system's own red is 3.6:1 on white.
    static let dangerText = dynamic(0xC9243F, 0xFF8A97)
    /// Sun: streak flame, warmth.
    static let warmth = dynamic(0xFFB22E, 0xFFB45C)

    // Sip 2.0 additions.
    static let plainBackground = dynamic(0xF4F7FB, 0x0B1220)
    /// White list cards on plain pages.
    static let card = dynamic(0xFFFFFF, 0x162036)
    static let cardSoft = dynamic(0xF1F6FC, 0x1B2740)
    /// Selected chip and preset fill; `link` text on it.
    static let selectedTint = dynamic(0xDDE7F8, 0x24365A)
    static let coral = Color(hex: 0xF0496A)
    static let sand = Color(hex: 0xF6E7C3)
    static let surfaceAqua = Color(hex: 0x58CBF8)
    static let deep = Color(hex: 0x1259C3)
    static let abyss = Color(hex: 0x0A2F7A)
    static let violet = Color(hex: 0x7B4FE0)
    static let teal = Color(hex: 0x17A596)
    static let brown = Color(hex: 0x8A5A2B)
    /// Mint for small text: dark enough on white, bright enough on the dark surface.
    static let mintText = dynamic(0x0E7A53, 0x2BC48A)
    static let ink = Color(hex: 0x0B1220)

    static let waterTop = dynamic(0x7CC0FF, 0x1F5FB8)  // dark: white text over it stays above 4.5:1
    static let waterBottom = dynamic(0x3B9BFF, 0x0B3F9E)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}

/// The nine Figma type styles mapped to Dynamic Type styles.
enum SipFont {
    static let largeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let title = Font.system(.title2, design: .rounded, weight: .bold)
    static let headline = Font.headline
    static let body = Font.body
    static let row = Font.callout.weight(.medium)
    static let sectionHeader = Font.subheadline.weight(.semibold)
    static let footnote = Font.footnote
    static let caption = Font.caption.weight(.medium)
}

enum SipSpace {
    static let margin: CGFloat = 20
    static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 24, xxl: CGFloat = 32
    /// Sip 2.0 `[Figma2]`.
    static let floatingMargin: CGFloat = 16, cardGap: CGFloat = 16, groupLabelGap: CGFloat = 8
}

enum SipRadius {
    static let card: CGFloat = 20
    static let button: CGFloat = 26
    /// Sip 2.0 `[Figma2]`.
    static let listCard: CGFloat = 22, softCard: CGFloat = 24, glassCard: CGFloat = 24, collapsedHeader: CGFloat = 26
    static let primaryButton: CGFloat = 28, quickAdd: CGFloat = 29, chip: CGFloat = 19, preset: CGFloat = 21
    static let tag: CGFloat = 15, iconTile: CGFloat = 12, iconTileSmall: CGFloat = 10
}

/// Sip 2.0 sizes `[Figma2]`. Heights are minimums: anything holding text grows with it.
enum SipSize {
    static let primaryButtonHeight: CGFloat = 56, listRowHeight: CGFloat = 54, chipHeight: CGFloat = 36, presetHeight: CGFloat = 42
    static let paceChipHeight: CGFloat = 30, iconTile: CGFloat = 36, iconTileSmall: CGFloat = 32, backButton: CGFloat = 44
    static let quickAdd = CGSize(width: 118, height: 58)
}

/// Sip 2.0 type roles (upgrade prompt 5.2): SF Pro Rounded, each scaling with a Dynamic Type style.
struct SipTextStyle: Sendable {
    let size: CGFloat
    let weight: Font.Weight
    let relativeTo: Font.TextStyle
    var design: Font.Design = .rounded
    /// Letter spacing as a fraction of the size (-0.02 is -2 percent).
    var tracking: CGFloat = 0

    static let heroNumber = SipTextStyle(size: 104, weight: .heavy, relativeTo: .largeTitle, tracking: -0.02)
    static let floodNumber = SipTextStyle(size: 92, weight: .heavy, relativeTo: .largeTitle)
    static let dialNumber = SipTextStyle(size: 68, weight: .heavy, relativeTo: .largeTitle)
    static let statHero = SipTextStyle(size: 60, weight: .heavy, relativeTo: .largeTitle)
    static let largeTitle = SipTextStyle(size: 34, weight: .bold, relativeTo: .largeTitle)
    static let pageTitle = SipTextStyle(size: 30, weight: .bold, relativeTo: .title)
    static let sectionTitle = SipTextStyle(size: 28, weight: .bold, relativeTo: .title)
    static let heroUnit = SipTextStyle(size: 28, weight: .bold, relativeTo: .title)
    static let statValue = SipTextStyle(size: 24, weight: .bold, relativeTo: .title2)
    static let sheetTitle = SipTextStyle(size: 20, weight: .bold, relativeTo: .title3)
    static let quickAdd = SipTextStyle(size: 19, weight: .bold, relativeTo: .headline)
    static let button = SipTextStyle(size: 17, weight: .bold, relativeTo: .headline)
    static let rowTitle = SipTextStyle(size: 16, weight: .semibold, relativeTo: .callout)
    static let rowTitleSmall = SipTextStyle(size: 15, weight: .semibold, relativeTo: .subheadline)
    static let chip = SipTextStyle(size: 14, weight: .semibold, relativeTo: .subheadline)
    static let tag = SipTextStyle(size: 13, weight: .semibold, relativeTo: .footnote)
    static let goalLabel = SipTextStyle(size: 12, weight: .semibold, relativeTo: .caption)
    static let body = SipTextStyle(size: 15, weight: .medium, relativeTo: .subheadline)
    static let footnote = SipTextStyle(size: 13, weight: .medium, relativeTo: .footnote)
    static let caption = SipTextStyle(size: 12, weight: .medium, relativeTo: .caption)
    static let micro = SipTextStyle(size: 11, weight: .medium, relativeTo: .caption2)
    static let legal = SipTextStyle(size: 12, weight: .regular, relativeTo: .caption, design: .default)
}

enum SipMotion {
    /// Tap and tab switch: stiffness 300, damping 30.
    static let tap = Animation.interpolatingSpring(stiffness: 300, damping: 30)
    /// Water rise after logging, 0.6 s.
    static let rise = Animation.spring(duration: 0.6, bounce: 0.25)
    /// Header collapse on scroll: stiffness 220, damping 26.
    static let collapse = Animation.interpolatingSpring(stiffness: 220, damping: 26)
    /// Lighting band change while the app is open.
    static let lighting = Animation.easeInOut(duration: 2)
}

/// The 72 pt rounded hero number, scaled with Dynamic Type.
struct BigNumber: View {
    let value: Int
    var unit: VolumeUnit = .ml
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 72

    var body: some View {
        Text(Units.number(value, unit))
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(value)))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
    }
}

/// A fixed display size (hero numbers, wordmarks) that still follows Dynamic Type.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    var tracking: CGFloat = 0

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo: Font.TextStyle = .largeTitle, tracking: CGFloat = 0) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: relativeTo)
        self.weight = weight
        self.design = design
        self.tracking = tracking
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design)).tracking(tracking * size)
    }
}

extension View {
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }

    /// A Sip 2.0 type role, scaled with its Dynamic Type style.
    func sipText(_ style: SipTextStyle) -> some View {
        modifier(ScaledFont(size: style.size, weight: style.weight, design: style.design, relativeTo: style.relativeTo, tracking: style.tracking))
    }

    /// Grows a small control's tappable area to 44 x 44 points without changing how it looks.
    func minTapTarget() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(.rect)
    }
}
