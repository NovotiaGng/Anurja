import Foundation

/// Decoders for the standard Bluetooth GATT measurements Anurja reads
/// (spec 8.2, 9.2 route 4). Pure functions over the raw bytes, so they are
/// tested without hardware. Byte layouts follow the Bluetooth SIG
/// specifications for each characteristic; multi-byte values are
/// little-endian.
public enum BluetoothMeasurement {
    public static let heartRateService = "180D"
    public static let heartRateMeasurement = "2A37"
    public static let cyclingPowerService = "1818"
    public static let cyclingPowerMeasurement = "2A63"
    public static let fitnessMachineService = "1826"
    public static let indoorBikeData = "2AD2"
    public static let treadmillData = "2ACD"

    private static func uint16(_ bytes: [UInt8], _ at: Int) -> Int? {
        at + 1 < bytes.count ? Int(bytes[at]) | Int(bytes[at + 1]) << 8 : nil
    }

    private static func int16(_ bytes: [UInt8], _ at: Int) -> Int? {
        uint16(bytes, at).map { Int(Int16(truncatingIfNeeded: $0)) }
    }

    /// Heart Rate Measurement (0x2A37): flags bit 0 says whether the value
    /// is 8 or 16 bits; bit 1-2 report skin contact. Returns nil when the
    /// sensor says it has no contact.
    public static func heartRate(_ data: Data) -> Int? {
        let bytes = [UInt8](data)
        guard let flags = bytes.first else { return nil }
        let contactSupported = flags & 0b100 != 0
        let contactDetected = flags & 0b010 != 0
        if contactSupported && !contactDetected { return nil }
        let value = flags & 1 == 0 ? (bytes.count > 1 ? Int(bytes[1]) : nil) : uint16(bytes, 1)
        guard let value, value > 0 else { return nil }
        return value
    }

    /// Cycling Power Measurement (0x2A63): 16-bit flags, then instantaneous
    /// power in watts (signed 16-bit).
    public static func cyclingPower(_ data: Data) -> Int? {
        int16([UInt8](data), 2)
    }

    public struct MachineReading: Hashable, Sendable {
        public var speedKilometresPerHour: Double?
        public var cadencePerMinute: Double?
        public var powerWatts: Int?
        public var distanceMetres: Int?
    }

    /// Indoor Bike Data (0x2AD2). Field presence follows the 16-bit flags;
    /// bit 0 clear means instantaneous speed is present.
    public static func indoorBike(_ data: Data) -> MachineReading? {
        let bytes = [UInt8](data)
        guard let flags = uint16(bytes, 0) else { return nil }
        var index = 2
        var reading = MachineReading()
        if flags & (1 << 0) == 0 { reading.speedKilometresPerHour = uint16(bytes, index).map { Double($0) / 100 }; index += 2 }
        if flags & (1 << 1) != 0 { index += 2 }                         // average speed
        if flags & (1 << 2) != 0 { reading.cadencePerMinute = uint16(bytes, index).map { Double($0) / 2 }; index += 2 }
        if flags & (1 << 3) != 0 { index += 2 }                         // average cadence
        if flags & (1 << 4) != 0 {                                      // total distance, 24-bit
            if index + 2 < bytes.count { reading.distanceMetres = Int(bytes[index]) | Int(bytes[index + 1]) << 8 | Int(bytes[index + 2]) << 16 }
            index += 3
        }
        if flags & (1 << 5) != 0 { index += 2 }                         // resistance level
        if flags & (1 << 6) != 0 { reading.powerWatts = int16(bytes, index); index += 2 }
        return reading
    }

    /// Treadmill Data (0x2ACD): bit 0 clear means instantaneous speed;
    /// bit 1 average speed; bit 2 total distance (24-bit).
    public static func treadmill(_ data: Data) -> MachineReading? {
        let bytes = [UInt8](data)
        guard let flags = uint16(bytes, 0) else { return nil }
        var index = 2
        var reading = MachineReading()
        if flags & (1 << 0) == 0 { reading.speedKilometresPerHour = uint16(bytes, index).map { Double($0) / 100 }; index += 2 }
        if flags & (1 << 1) != 0 { index += 2 }
        if flags & (1 << 2) != 0, index + 2 < bytes.count {
            reading.distanceMetres = Int(bytes[index]) | Int(bytes[index + 1]) << 8 | Int(bytes[index + 2]) << 16
        }
        return reading
    }
}
