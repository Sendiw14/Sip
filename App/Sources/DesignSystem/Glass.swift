import SwiftUI

/// The three Sip 2.0 glass recipes (upgrade prompt 5.4): the system glass tinted to match.
/// Reduce Transparency and Increase Contrast swap it for a solid fill with a 1 pt divider (master G-13).
enum SipGlass {
    /// Cards and chips over the day scene. Ink text measured 16.6:1 or better (SP-U4).
    case light
    /// Quick-add buttons, the undo toast.
    case lightSolid
    /// Chips and buttons under water and at night. Abyss at 0.80, not the design's 0.42 (D-30): white
    /// text measured 2.50:1 at 0.42 and 6.98:1 or better at 0.80 (SP-U4).
    case dark

    var tint: Color {
        switch self {
        case .light: .white.opacity(0.74)
        case .lightSolid: .white.opacity(0.96)
        case .dark: SipColor.abyss.opacity(0.80)
        }
    }

    var solid: Color {
        switch self {
        case .light, .lightSolid: .white
        case .dark: SipColor.abyss
        }
    }

    /// Text colour that passes on this recipe.
    var foreground: Color { self == .dark ? .white : SipColor.ink }
}

private struct SipGlassModifier<S: Shape>: ViewModifier {
    let recipe: SipGlass
    let shape: S
    var interactive = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content
                .background(recipe.solid, in: shape)
                .overlay(shape.stroke(recipe == .dark ? Color.white.opacity(0.4) : SipColor.ink.opacity(0.2), lineWidth: 1))
        } else {
            content.glassEffect(interactive ? .regular.tint(recipe.tint).interactive() : .regular.tint(recipe.tint), in: shape)
        }
    }
}

extension View {
    func sipGlass<S: Shape>(_ recipe: SipGlass, in shape: S, interactive: Bool = false) -> some View {
        modifier(SipGlassModifier(recipe: recipe, shape: shape, interactive: interactive))
    }
}

/// 9.3: a card on a hybrid screen, solid light glass in light appearance and the dark card in dark.
private struct HybridCard<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if scheme == .dark {
            content.background(SipColor.card, in: shape)
        } else {
            content.sipGlass(.lightSolid, in: shape)
        }
    }
}

extension View {
    func hybridCard<S: Shape>(in shape: S) -> some View { modifier(HybridCard(shape: shape)) }
}
