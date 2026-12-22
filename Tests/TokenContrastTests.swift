import SipCore
import SwiftUI
import UIKit
import XCTest
@testable import Sip

/// Every text and background token pair passes WCAG in light, dark and Increase Contrast
/// (upgrade prompt 9.3, TU1.01). 4.5:1 for body text, 3:1 where the pair is only used for large text.
@MainActor
final class TokenContrastTests: XCTestCase {
    private struct Pair {
        let name: String
        let text: Color
        let background: Color
        var minimum = 4.5
    }

    private let pairs: [Pair] = [
        Pair(name: "primary text on surface", text: SipColor.textPrimary, background: SipColor.surface),
        Pair(name: "secondary text on surface", text: SipColor.textSecondary, background: SipColor.surface),
        Pair(name: "primary text on plain page", text: SipColor.textPrimary, background: SipColor.plainBackground),
        Pair(name: "secondary text on plain page", text: SipColor.textSecondary, background: SipColor.plainBackground),
        Pair(name: "primary text on card", text: SipColor.textPrimary, background: SipColor.card),
        Pair(name: "secondary text on card", text: SipColor.textSecondary, background: SipColor.card),
        Pair(name: "primary text on soft card", text: SipColor.textPrimary, background: SipColor.cardSoft),
        Pair(name: "secondary text on soft card", text: SipColor.textSecondary, background: SipColor.cardSoft),
        Pair(name: "link on card", text: SipColor.link, background: SipColor.card),
        Pair(name: "link on plain page", text: SipColor.link, background: SipColor.plainBackground),
        Pair(name: "link on soft card (secondary button)", text: SipColor.link, background: SipColor.cardSoft),
        Pair(name: "link on selected tint (preset)", text: SipColor.link, background: SipColor.selectedTint),
        Pair(name: "white on action (primary button)", text: .white, background: SipColor.action),
        Pair(name: "ink on water (accent button)", text: SipColor.ink, background: SipColor.accentWater),
        Pair(name: "white on danger (17 pt bold only)", text: .white, background: SipColor.danger, minimum: 3),
        Pair(name: "danger text on card", text: SipColor.dangerText, background: SipColor.card),
        Pair(name: "danger text on soft card (secondary button)", text: SipColor.dangerText, background: SipColor.cardSoft),
        Pair(name: "danger text on raised list page", text: SipColor.dangerText, background: SipColor.surfaceRaised),
        Pair(name: "danger text on plain page", text: SipColor.dangerText, background: SipColor.plainBackground),
        // The card is white in light. In dark, mint text is drawn on the dark card only: onboarding stays light (D-113).
        Pair(name: "mint text on card", text: SipColor.mintText, background: SipColor.card),
        Pair(name: "white on abyss (dark glass, solid)", text: .white, background: SipColor.abyss),
        Pair(name: "secondary text on raised list page (TU5.03)", text: SipColor.textSecondary, background: SipColor.surfaceRaised),
        Pair(name: "sky secondary text on card (TU5.04)", text: SipColor.textOnSkySecondary, background: SipColor.card),
        Pair(name: "sky secondary text on surface (TU5.04)", text: SipColor.textOnSkySecondary, background: SipColor.surface),
        Pair(name: "ink on forecast chip (TU5.04)", text: SipColor.ink, background: Color(hex: 0xFFF1D6)),
    ]

    private let traits: [(String, UITraitCollection)] = [
        ("light", UITraitCollection { $0.userInterfaceStyle = .light }),
        ("dark", UITraitCollection { $0.userInterfaceStyle = .dark }),
        ("light, increased contrast", UITraitCollection { $0.userInterfaceStyle = .light; $0.accessibilityContrast = .high }),
        ("dark, increased contrast", UITraitCollection { $0.userInterfaceStyle = .dark; $0.accessibilityContrast = .high }),
    ]

    private func rgba(_ color: Color, _ traits: UITraitCollection) -> RGBA {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return RGBA(r: r, g: g, b: b, a: a)
    }

    func testEveryPairPassesInEveryAppearance() {
        for (mode, trait) in traits {
            for pair in pairs {
                let background = rgba(pair.background, trait)
                let text = rgba(pair.text, trait).over(background)
                let ratio = RGBA.contrast(text, background)
                XCTAssertGreaterThanOrEqual(ratio, pair.minimum, "\(pair.name) in \(mode): \(String(format: "%.2f", ratio)):1")
            }
        }
    }
}
