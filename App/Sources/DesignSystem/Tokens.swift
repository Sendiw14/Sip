import SipCore
import SwiftUI
import UIKit

/// Semantic colours (section 6.5, 9.2). Light values are from Figma; dark values are [assumed]
/// until read from the "Sip colour (Light, Dark)" variable collection.
enum SipColor {
    static let textPrimary = dynamic(0x0B1220, 0xF4F7FB)
    static let textSecondary = dynamic(0x5B6472, 0xA6B0C0)
    static let surface = dynamic(0xFFFFFF, 0x050912)
    static let surfaceRaised = dynamic(0xF4F8FD, 0x171C29)
    static let divider = dynamic(0xE6EDF6, 0x2A3243)
    /// Fill for primary buttons; white text on it is 6.39:1 (B-01).
    static let action = dynamic(0x0B57D0, 0x0B57D0)
    /// Link and tinted text.
    static let link = dynamic(0x0B57D0, 0x7DB3FF)
    /// Water art and accent buttons; only Ink text on it (B-02).
    static let accentWater = dynamic(0x3B9BFF, 0x3B9BFF)
    /// Mint, Coral and Sun are for icons, rings and 24 pt+ text only (B-03).
    static let success = dynamic(0x1AA873, 0x2BC48A)
    static let danger = dynamic(0xFF5A6E, 0xFF6F80)
    static let warmth = dynamic(0xFFA940, 0xFFB45C)
    static let ink = Color(hex: 0x0B1220)
    static let paceFill = dynamic(0xDCE9FB, 0x1D2B45)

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
}

enum SipRadius {
    static let card: CGFloat = 20
    static let bigCard: CGFloat = 30
    static let button: CGFloat = 26
}

enum SipMotion {
    /// Tap and tab switch: stiffness 300, damping 30.
    static let tap = Animation.interpolatingSpring(stiffness: 300, damping: 30)
    /// Water rise after logging, 0.6 s.
    static let rise = Animation.spring(duration: 0.6, bounce: 0.25)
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

    init(size: CGFloat, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }

    /// Grows a small control's tappable area to 44 x 44 points without changing how it looks.
    func minTapTarget() -> some View {
        frame(minWidth: 44, minHeight: 44).contentShape(.rect)
    }
}
