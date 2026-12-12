import Foundation

// Exercise detection pipeline (spec 8.6), pure Swift so every step is tested
// without a camera or a watch. The app feeds it pose frames from MediaPipe
// and motion samples from the watch; nothing here keeps any image.

// MARK: - Inputs

public struct Point3: Codable, Hashable, Sendable {
    // Coordinates keep their standard names: they are the keys of saved
    // recordings and of the trainer's fixtures.
    // swiftlint:disable:next identifier_name
    public var x: Double
    // swiftlint:disable:next identifier_name
    public var y: Double
    // swiftlint:disable:next identifier_name
    public var z: Double

    // swiftlint:disable:next identifier_name
    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    static func - (lhs: Point3, rhs: Point3) -> Point3 {
        Point3(x: lhs.x - rhs.x, y: lhs.y - rhs.y, z: lhs.z - rhs.z)
    }
    static func + (lhs: Point3, rhs: Point3) -> Point3 {
        Point3(x: lhs.x + rhs.x, y: lhs.y + rhs.y, z: lhs.z + rhs.z)
    }
    func scaled(_ factor: Double) -> Point3 { Point3(x: x * factor, y: y * factor, z: z * factor) }
    func dot(_ other: Point3) -> Double { x * other.x + y * other.y + z * other.z }
    var length: Double { dot(self).squareRoot() }
}

/// One camera frame's pose: 33 landmarks in normalised image coordinates and
/// in metres around the hips (MediaPipe world coordinates, y pointing down).
public struct PoseFrame: Codable, Hashable, Sendable {
    /// Seconds since 1970, on the phone's clock.
    public var time: TimeInterval
    public var image: [PoseLandmark]
    public var world: [Point3]

    public init(time: TimeInterval, image: [PoseLandmark], world: [Point3]) {
        self.time = time
        self.image = image
        self.world = world
    }
}

/// One watch motion reading: user acceleration in g and rotation rate in
/// rad/s, with the time already moved onto the phone's clock.
public struct MotionSample: Codable, Hashable, Sendable {
    public var time: TimeInterval
    public var acceleration: Point3
    public var rotation: Point3

    public init(time: TimeInterval, acceleration: Point3, rotation: Point3) {
        self.time = time
        self.acceleration = acceleration
        self.rotation = rotation
    }
}

// MARK: - Clock alignment

/// The watch clock's offset from the phone's, from ping round trips
/// (the NTP method): the phone sends at t0, the watch receives at t1 and
/// replies at t2, the phone receives at t3. The round trip with the
/// smallest delay gives the most trustworthy offset.
public struct ClockOffset: Sendable {
    public struct Exchange: Sendable {
        public var sent: TimeInterval, watchReceived: TimeInterval, watchReplied: TimeInterval, received: TimeInterval

        public init(
            sent: TimeInterval, watchReceived: TimeInterval, watchReplied: TimeInterval, received: TimeInterval
        ) {
            self.sent = sent
            self.watchReceived = watchReceived
            self.watchReplied = watchReplied
            self.received = received
        }

        var delay: TimeInterval { (received - sent) - (watchReplied - watchReceived) }
        /// Watch time minus phone time.
        var offset: TimeInterval { ((watchReceived - sent) + (watchReplied - received)) / 2 }
    }

    private var exchanges: [Exchange] = []

    public init() {}

    public mutating func add(_ exchange: Exchange) {
        guard exchange.delay >= 0 else { return }
        exchanges.append(exchange)
        if exchanges.count > 16 { exchanges.removeFirst() }
    }

    /// Watch time minus phone time, or nil before any exchange.
    public var offset: TimeInterval? { exchanges.min { $0.delay < $1.delay }?.offset }

    /// Moves a watch timestamp onto the phone's clock.
    public func phoneTime(_ watchTime: TimeInterval) -> TimeInterval? { offset.map { watchTime - $0 } }
}
