import AnurjaKit
import CoreBluetooth
import CoreNFC
import Foundation
import HomeKit
import SwiftUI
import VisionKit

// MARK: - Connected devices (spec 9.2)

/// Apple Health and Bluetooth heart rate sensors. Bluetooth is turned on
/// only when the person adds a sensor; after that the sensor reconnects by
/// itself whenever it is in range.
@MainActor
final class DeviceConnections: NSObject, DeviceConnectionService {
    private static let sourcesKey = "devices.sources"
    private(set) var sources: [DataSource] = [] {
        didSet { save() }
    }
    var onHeartRate: ((HeartRatePoint) -> Void)?

    private let health: any HealthDataProvider
    private var central: CBCentralManager?
    private var sensors: [UUID: CBPeripheral] = [:]
    private var poweredOn: [CheckedContinuation<Bool, Never>] = []
    private var found: CheckedContinuation<CBPeripheral?, Never>?

    init(health: any HealthDataProvider) {
        self.health = health
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.sourcesKey),
            let saved = try? JSONDecoder().decode([DataSource].self, from: data) {
            sources = saved
        }
        if sources.contains(where: { $0.route == .bluetoothHeartRate }) { makeCentral() }
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(sources), forKey: Self.sourcesKey)
    }

    func isAvailable(_ route: DataRoute) -> Bool {
        switch route {
        case .healthKit: health.isAvailable && !sources.contains { $0.route == .healthKit }
        case .bluetoothHeartRate: true
        case .vendorCloud, .aggregator, .fileImport: false
        }
    }

    func connect(_ route: DataRoute) async -> Bool {
        switch route {
        case .healthKit:
            guard await health.requestAuthorization() else { return false }
            add(
                DataSource(
                    id: "healthkit", name: String(localized: "Apple Health"), route: .healthKit,
                    isPrimary: sources.isEmpty, lastSync: Date(),
                    types: Dictionary(uniqueKeysWithValues: VitalKind.allCases.map { ($0, DataTypeSetting()) })))
            return true
        case .bluetoothHeartRate:
            guard let sensor = await findHeartRateSensor() else { return false }
            sensors[sensor.identifier] = sensor
            sensor.delegate = self
            central?.connect(sensor)
            add(
                DataSource(
                    id: "ble." + sensor.identifier.uuidString,
                    name: sensor.name ?? String(localized: "Heart rate sensor"), route: .bluetoothHeartRate,
                    isPrimary: false, lastSync: nil, types: [.heartRate: DataTypeSetting()]))
            return true
        case .vendorCloud, .aggregator, .fileImport:
            return false
        }
    }

    private func add(_ source: DataSource) {
        sources.removeAll { $0.id == source.id }
        sources.append(source)
    }

    /// Anurja keeps no copy of what Apple Health or a sensor provides beyond
    /// the readings saved in workouts, so there is nothing else to delete.
    func disconnect(sourceID: String, deleteImported: Bool) async {
        if sourceID.hasPrefix("ble."), let id = UUID(uuidString: String(sourceID.dropFirst(4))),
            let sensor = sensors.removeValue(forKey: id) {
            central?.cancelPeripheralConnection(sensor)
        }
        sources.removeAll { $0.id == sourceID }
    }

    func update(_ source: DataSource) {
        guard let index = sources.firstIndex(where: { $0.id == source.id }) else { return }
        if source.isPrimary {
            for other in sources.indices where other != index { sources[other].isPrimary = false }
        }
        sources[index] = source
    }

    // MARK: Bluetooth

    nonisolated private static let heartRateService = CBUUID(string: BluetoothMeasurement.heartRateService)
    nonisolated private static let heartRateMeasurement = CBUUID(string: BluetoothMeasurement.heartRateMeasurement)

    private func makeCentral() {
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    private func isPoweredOn() async -> Bool {
        makeCentral()
        guard let central else { return false }
        if central.state == .poweredOn { return true }
        if central.state != .unknown && central.state != .resetting { return false }
        return await withCheckedContinuation { poweredOn.append($0) }
    }

    /// Scans for up to 20 seconds and takes the first sensor that
    /// advertises the standard heart rate service.
    private func findHeartRateSensor() async -> CBPeripheral? {
        guard await isPoweredOn(), let central else { return nil }
        central.scanForPeripherals(withServices: [Self.heartRateService])
        let timeout = Task { @MainActor in
            try? await Task.sleep(for: .seconds(20))
            self.foundSensor(nil)
        }
        let sensor = await withCheckedContinuation { found = $0 }
        timeout.cancel()
        return sensor
    }

    private func foundSensor(_ sensor: CBPeripheral?) {
        central?.stopScan()
        found?.resume(returning: sensor)
        found = nil
    }

    private func reconnectSaved() {
        guard let central else { return }
        let ids = sources.filter { $0.route == .bluetoothHeartRate }.compactMap {
            UUID(uuidString: String($0.id.dropFirst(4)))
        }
        for sensor in central.retrievePeripherals(withIdentifiers: ids) {
            sensors[sensor.identifier] = sensor
            sensor.delegate = self
            central.connect(sensor)
        }
    }

    private func received(_ data: Data, from sensor: CBPeripheral) {
        let id = "ble." + sensor.identifier.uuidString
        guard let bpm = BluetoothMeasurement.heartRate(data),
            let index = sources.firstIndex(where: { $0.id == id }), sources[index].types[.heartRate]?.isEnabled != false
        else { return }
        let point = HeartRatePoint(date: Date(), bpm: Double(bpm))
        guard
            WearableNormalizer.flagQuality([
                VitalSample(kind: .heartRate, value: point.bpm, date: point.date, sourceID: id)
            ]).first?.isLowQuality == false
        else { return }
        if (sources[index].lastSync.map { point.date.timeIntervalSince($0) > 60 }) ?? true {
            sources[index].lastSync = point.date
        }
        onHeartRate?(point)
    }
}

extension DeviceConnections: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            let isOn = central.state == .poweredOn
            if central.state != .unknown && central.state != .resetting {
                poweredOn.forEach { $0.resume(returning: isOn) }
                poweredOn = []
            }
            if isOn { reconnectSaved() }
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        MainActor.assumeIsolated { foundSensor(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.heartRateService])
    }

    /// A sensor out of range reconnects when it comes back.
    nonisolated func centralManager(
        _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
    ) {
        MainActor.assumeIsolated {
            if sensors[peripheral.identifier] != nil { central.connect(peripheral) }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == Self.heartRateService {
            peripheral.discoverCharacteristics([Self.heartRateMeasurement], for: service)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
    ) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.heartRateMeasurement {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?
    ) {
        guard let data = characteristic.value else { return }
        MainActor.assumeIsolated { received(data, from: peripheral) }
    }
}
