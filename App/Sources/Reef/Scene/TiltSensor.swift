import CoreMotion
import Foundation

/// M-01: leans the surface with the phone, up to 4 degrees, through a low-pass filter.
/// Started by Today only when Reduce Motion and Low Power Mode are off; the simulator has no device motion.
@MainActor
final class TiltSensor {
    static let maxLean = 4.0 * .pi / 180
    private let manager = CMMotionManager()
    private var filtered = 0.0

    func start(into world: ReefWorld) {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self, weak world] motion, _ in
            guard let self, let world, let g = motion?.gravity else { return }
            // Roll of the screen: 0 held upright, positive tipped right. The water stays level, so it leans against it.
            let roll = atan2(g.x, -g.y)
            self.filtered += (roll - self.filtered) * 0.12
            world.tilt = -max(-Self.maxLean, min(Self.maxLean, self.filtered * 0.25))
        }
    }

    func stop(_ world: ReefWorld) {
        manager.stopDeviceMotionUpdates()
        filtered = 0
        world.tilt = 0
    }
}
