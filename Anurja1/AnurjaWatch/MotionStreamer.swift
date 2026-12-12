import AnurjaKit
import CoreMotion
import Foundation

/// Streams wrist motion to the phone during a camera detection set: 50
/// readings a second, sent in half-second batches.
@MainActor
final class MotionStreamer {
    private let manager = CMMotionManager()
    private var batch: [MotionSample] = []
    private let send: ([MotionSample]) -> Void

    init(send: @escaping ([MotionSample]) -> Void) {
        self.send = send
    }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 50
        // Motion timestamps count from boot; this moves them to wall-clock time.
        let bootTime = Date().timeIntervalSince1970 - ProcessInfo.processInfo.systemUptime
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let accel = motion.userAcceleration, rate = motion.rotationRate
            let sample = MotionSample(
                time: bootTime + motion.timestamp, acceleration: Point3(x: accel.x, y: accel.y, z: accel.z),
                rotation: Point3(x: rate.x, y: rate.y, z: rate.z))
            MainActor.assumeIsolated { self?.add(sample) }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        flush()
    }

    private func add(_ sample: MotionSample) {
        batch.append(sample)
        if batch.count >= 25 { flush() }
    }

    private func flush() {
        guard !batch.isEmpty else { return }
        send(batch)
        batch = []
    }
}
