import SipCore
import SwiftUI

/// Deterministic random numbers so the reef looks the same after relaunch (10.6).
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }

    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// Original parametric fish and coral, drawn in code (N-12). The fish is the fallback for species without
/// Sip 2.0 art (D-23), drawn to the paper-cut rules of 6.6: flat fills, one light from above, a darker fin layer,
/// no outlines.
enum ReefArt {
    static func drawFish(_ species: Species, in ctx: inout GraphicsContext, at p: CGPoint, length: CGFloat,
                         facingRight: Bool, wag: Double, silhouette: Bool = false) {
        var c = ctx
        c.translateBy(x: p.x, y: p.y)
        c.scaleBy(x: facingRight ? 1 : -1, y: 1)
        let heightRatio: CGFloat = [0.4, 0.62, 0.3][min(max(species.shape, 0), 2)]
        let bodyH = length * heightRatio
        let bodyColor = silhouette ? Color.black.opacity(0.25) : Color(hex: species.bodyHex)
        let finColor = silhouette ? Color.black.opacity(0.2) : Color(hex: species.finHex).mix(with: .black, by: 0.18)

        let tailX = -length * 0.42
        let swing = CGFloat(sin(wag)) * bodyH * 0.25
        var tail = Path()
        tail.move(to: CGPoint(x: tailX + length * 0.05, y: 0))
        tail.addLine(to: CGPoint(x: tailX - length * 0.22, y: -bodyH * 0.55 + swing))
        tail.addQuadCurve(to: CGPoint(x: tailX - length * 0.22, y: bodyH * 0.55 + swing),
                          control: CGPoint(x: tailX - length * 0.12, y: swing))
        tail.closeSubpath()
        c.fill(tail, with: .color(finColor))

        var dorsal = Path()
        dorsal.move(to: CGPoint(x: -length * 0.15, y: -bodyH * 0.42))
        dorsal.addQuadCurve(to: CGPoint(x: length * 0.12, y: -bodyH * 0.45), control: CGPoint(x: -length * 0.05, y: -bodyH * 0.85))
        dorsal.closeSubpath()
        c.fill(dorsal, with: .color(finColor))

        let body = Path(ellipseIn: CGRect(x: -length * 0.45, y: -bodyH / 2, width: length * 0.9, height: bodyH))
        c.fill(body, with: .color(bodyColor))
        if !silhouette {
            var band = c
            band.clip(to: body)
            // The one light from above: a soft highlight over the top of the body.
            band.fill(Path(ellipseIn: CGRect(x: -length * 0.36, y: -bodyH * 0.5, width: length * 0.72, height: bodyH * 0.5)),
                      with: .color(.white.opacity(0.18)))
            band.fill(Path(CGRect(x: -length * 0.05, y: -bodyH, width: length * 0.1, height: bodyH * 2)),
                      with: .color(finColor.opacity(0.85)))
            c.fill(Path(ellipseIn: CGRect(x: length * 0.22, y: -bodyH * 0.18, width: length * 0.1, height: length * 0.1)),
                   with: .color(Color(hex: 0x0B1220)))
            c.fill(Path(ellipseIn: CGRect(x: length * 0.25, y: -bodyH * 0.15, width: length * 0.035, height: length * 0.035)),
                   with: .color(.white))
        }
    }

    /// A branching coral colony grown from a seed.
    static func drawCoral(seed: UInt64, in ctx: inout GraphicsContext, base: CGPoint, height: CGFloat, sway: Double, colorHex: UInt32) {
        var rng = SeededRandom(seed: seed)
        let color = Color(hex: colorHex)
        func branch(from p: CGPoint, angle: Double, length: CGFloat, width: CGFloat, depth: Int) {
            let bend = sin(sway + Double(depth)) * 0.04
            let end = CGPoint(x: p.x + cos(angle + bend) * length, y: p.y - sin(angle + bend) * length)
            var path = Path()
            path.move(to: p)
            path.addLine(to: end)
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            guard depth > 0 else {
                ctx.fill(Path(ellipseIn: CGRect(x: end.x - width, y: end.y - width, width: width * 2, height: width * 2)),
                         with: .color(color.opacity(0.9)))
                return
            }
            let count = depth > 2 ? 2 : Int(rng.range(2, 3.99))
            for _ in 0..<count {
                branch(from: end, angle: angle + rng.range(-0.7, 0.7), length: length * CGFloat(rng.range(0.6, 0.8)),
                       width: max(2, width * 0.72), depth: depth - 1)
            }
        }
        branch(from: base, angle: .pi / 2, length: height * 0.35, width: height * 0.09, depth: 3)
    }
}

/// A single species picture for the Reefdex and detail cards.
struct SpeciesPortrait: View {
    let species: Species
    let found: Bool

    var body: some View {
        Canvas { ctx, size in
            ReefArt.drawFish(species, in: &ctx, at: CGPoint(x: size.width * 0.55, y: size.height / 2),
                             length: size.width * 0.62, facingRight: true, wag: 0.4, silhouette: !found)
        }
        .accessibilityHidden(true)
    }
}
