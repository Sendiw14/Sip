import SwiftUI

/// The living vessel (WOW-02): layered sine waves and rising bubbles over a water level that springs.
/// Reduce Motion and Low Power Mode draw a still level.
struct VesselView: View {
    let progress: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var level: Double = 0
    private let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        VesselCanvas(level: level, still: reduceMotion, lowPower: lowPower)
            .onAppear { level = clamped }
            .onChange(of: progress) {
                if reduceMotion { level = clamped } else { withAnimation(SipMotion.rise) { level = clamped } }
            }
            .accessibilityHidden(true)
    }

    private var clamped: Double { min(max(progress, 0), 1) }
}

/// Animatable so the drawn level interpolates while the spring runs.
private struct VesselCanvas: View, Animatable {
    var level: Double
    let still: Bool
    let lowPower: Bool

    nonisolated var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: lowPower ? 1 / 30 : nil, paused: still)) { timeline in
            let t = still ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                draw(in: &ctx, size: size, time: t)
            }
        }
    }

    private func draw(in ctx: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let h = size.height, w = size.width
        let surface = h * (1 - (0.06 + level * 0.88))
        let gradient = Gradient(colors: [SipColor.waterTop, SipColor.waterBottom])

        for layer in 0..<2 {
            let amplitude = h * (layer == 0 ? 0.018 : 0.012)
            let speed = layer == 0 ? 1.1 : -0.8
            let phase = time * speed + Double(layer) * 1.7
            var path = Path()
            path.move(to: CGPoint(x: 0, y: h))
            for x in stride(from: 0, through: w, by: 3) {
                let y = surface + sin(Double(x / w) * .pi * 2.4 + phase) * amplitude + Double(layer) * 6
                path.addLine(to: CGPoint(x: x, y: y))
            }
            path.addLine(to: CGPoint(x: w, y: h))
            path.closeSubpath()
            ctx.opacity = layer == 0 ? 0.55 : 1
            ctx.fill(path, with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: surface), endPoint: CGPoint(x: 0, y: h)))
        }

        ctx.opacity = 0.6
        for i in 0..<7 {
            let seed = Double(i) * 37.3
            let x = (seed.truncatingRemainder(dividingBy: 1) + Double(i) / 7) * w
            let rise = (time * (18 + Double(i) * 3) + seed * 9).truncatingRemainder(dividingBy: max(h - surface, 1))
            let y = h - rise
            guard y > surface + 8 else { continue }
            let r = 2 + Double(i % 3)
            ctx.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white), lineWidth: 1.2)
        }
    }
}
