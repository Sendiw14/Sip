import SwiftUI

// Water shared by the app, widgets, Live Activity and Watch (8.3): one fill, one wave, one MiniWater.
// Self-contained (no app tokens) so the watchOS targets can compile it.

/// The water gradient, light at the surface to deep at the bottom.
enum WaterFill {
    static let gradient = LinearGradient(
        stops: [.init(color: Color(red: 0x58 / 255, green: 0xCB / 255, blue: 0xF8 / 255), location: 0),
                .init(color: Color(red: 0x24 / 255, green: 0x96 / 255, blue: 0xF0 / 255), location: 0.30),
                .init(color: Color(red: 0x12 / 255, green: 0x59 / 255, blue: 0xC3 / 255), location: 0.68),
                .init(color: Color(red: 0x0A / 255, green: 0x2F / 255, blue: 0x7A / 255), location: 1)],
        startPoint: .top, endPoint: .bottom)
}

/// A still wave-topped fill, 0 to 1, clipped by its container.
struct WaveFill: Shape {
    var level: Double
    var amplitude: CGFloat = 3

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - rect.height * min(max(level, 0), 1)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: top))
        let steps = 24
        for i in 0...steps {
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(steps)
            p.addLine(to: CGPoint(x: x, y: top + sin(CGFloat(i) / CGFloat(steps) * 2 * .pi) * amplitude))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Small still water with a wave top and one or two still fish (Duo glasses, share card, widgets, Watch).
/// `tone` replaces the gradient with one colour, for tinted and clear widget styles.
struct MiniWater: View {
    let level: Double
    var fish: [String] = ["clown-fish"]
    var corner: CGFloat = 22
    var track: Color = Color.primary.opacity(0.05)
    var tone: Color?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                track
                if let tone {
                    WaveFill(level: level).fill(tone)
                } else {
                    WaveFill(level: level).fill(WaterFill.gradient)
                }
                ForEach(Array(fish.prefix(2).enumerated()), id: \.offset) { i, name in
                    Image(name).resizable().scaledToFit()
                        .frame(width: proxy.size.width * (i == 0 ? 0.36 : 0.26))
                        .position(x: proxy.size.width * (i == 0 ? 0.42 : 0.7),
                                  y: proxy.size.height * (1 - level * (i == 0 ? 0.45 : 0.7)))
                        .opacity(level > 0.15 && tone == nil ? 1 : 0)
                }
            }
        }
        .clipShape(.rect(cornerRadius: corner))
        .accessibilityHidden(true)
    }
}
