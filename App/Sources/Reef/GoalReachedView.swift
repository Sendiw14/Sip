import SipCore
import SwiftUI

/// 23 and 23a: once per day on the first crossing of 100%. The ring fills, bubbles burst for 1.2 s once
/// and a coral blooms in the medallion (A-02: the art is drawn in code). Reduce Motion: ring fills, no particles.
struct GoalReachedView: View {
    let celebration: Celebration
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ring: Double = 0
    @State private var shownML = 0
    @State private var burstStart: Date?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x3B9BFF), Color(hex: 0x0B57D0)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if let burstStart, !reduceMotion { BubbleBurst(start: burstStart).ignoresSafeArea().allowsHitTesting(false) }
            VStack(spacing: SipSpace.xl) {
                Spacer()
                Text("GOAL REACHED · \(celebration.reachedAt.formatted(date: .omitted, time: .shortened))")
                    .font(SipFont.caption).foregroundStyle(.white.opacity(0.9))
                ZStack {
                    ProgressRing(progress: ring, lineWidth: 14, tint: .white)
                    Canvas { ctx, size in
                        ReefArt.drawCoral(seed: 42, in: &ctx, base: CGPoint(x: size.width / 2, y: size.height * 0.85),
                                          height: size.height * 0.9 * ring, sway: 0, colorHex: 0xFF7A8C)
                    }
                    .padding(34)
                    .clipShape(.circle)
                }
                .frame(width: 200, height: 200)
                .accessibilityHidden(true)
                VStack(spacing: SipSpace.xs) {
                    BigNumber(value: shownML).foregroundStyle(.white)
                    Text("millilitres today").font(SipFont.headline).foregroundStyle(.white.opacity(0.9))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(celebration.countedML) millilitres today")
                Text(streakLine).font(SipFont.body).foregroundStyle(.white).multilineTextAlignment(.center)
                Spacer()
                VStack(spacing: SipSpace.m) {
                    Button("See your reef") {
                        model.selectedTab = .reef
                        dismiss()
                    }
                    .buttonStyle(SipButtonStyle(kind: .accent))
                    Button("Done") { dismiss() }
                        .font(.headline).foregroundStyle(.white).frame(minHeight: 44)
                }
            }
            .padding(.horizontal, SipSpace.margin)
            .padding(.bottom, SipSpace.l)
        }
        .sensoryFeedback(.success, trigger: ring) { _, new in new >= 1 }
        .accessibilityIdentifier("screen.23")
        .task {
            if reduceMotion {
                ring = 1
                shownML = celebration.countedML
                return
            }
            withAnimation(.easeOut(duration: 1.0)) { ring = 1 }
            withAnimation(.easeOut(duration: 1.0)) { shownML = celebration.countedML }
            try? await Task.sleep(for: .seconds(0.8))
            burstStart = .now
        }
    }

    private var streakLine: String {
        let s = celebration.streak
        return s > 1 ? "\(s)-day streak. A new coral just bloomed in your reef." : "A new coral just bloomed in your reef."
    }
}

/// One-shot 1.2 s bubble burst (WOW-14).
private struct BubbleBurst: View {
    let start: Date

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { ctx, size in
                guard elapsed < 1.2 else { return }
                let progress = elapsed / 1.2
                let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
                for i in 0..<36 {
                    var rng = SeededRandom(seed: UInt64(i))
                    let angle = rng.range(0, .pi * 2)
                    let distance = rng.range(80, 260) * progress
                    let r = rng.range(3, 9) * (1 - progress * 0.5)
                    let p = CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance - progress * 40)
                    ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                               with: .color(.white.opacity(1 - progress)), lineWidth: 1.5)
                }
            }
        }
    }
}
