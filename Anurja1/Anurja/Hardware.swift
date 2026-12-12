import AnurjaKit
import CoreBluetooth
import CoreNFC
import Foundation
import HomeKit
import SwiftUI
import VisionKit

// MARK: - Home (spec 4.3)

/// The Home app's homes, rooms, sensor readings and scenes. Anurja asks for
/// Home access only when the person turns Home view on.
@MainActor
final class HomeKitEnvironment: NSObject, HomeEnvironmentService, HMHomeManagerDelegate {
    private static let enabledKey = "home.enabled"
    private var manager: HMHomeManager?
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var loaded = false

    override init() {
        super.init()
        if UserDefaults.standard.bool(forKey: Self.enabledKey) { makeManager() }
    }

    var isAvailable: Bool {
        guard let manager else { return false }
        return manager.authorizationStatus.contains(.authorized)
    }

    func requestAccess() async -> Bool {
        UserDefaults.standard.set(true, forKey: Self.enabledKey)
        makeManager()
        await homesLoaded()
        return isAvailable
    }

    private func makeManager() {
        guard manager == nil else { return }
        let manager = HMHomeManager()
        manager.delegate = self
        self.manager = manager
    }

    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        Task { @MainActor in
            loaded = true
            waiting.forEach { $0.resume() }
            waiting = []
        }
    }

    private func homesLoaded() async {
        guard !loaded, manager != nil else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func places() async -> [HomePlace] {
        guard manager != nil else { return [] }
        await homesLoaded()
        guard isAvailable, let homes = manager?.homes else { return [] }
        var places: [HomePlace] = []
        for home in homes {
            var rooms: [HomeRoom] = []
            for room in home.rooms {
                rooms.append(HomeRoom(id: room.uniqueIdentifier.uuidString, name: room.name, conditions: await conditions(in: room)))
            }
            let scenes = home.actionSets.filter(Self.isSafe).map { HomeScene(id: $0.uniqueIdentifier.uuidString, name: $0.name) }
            places.append(HomePlace(id: home.uniqueIdentifier.uuidString, name: home.name, kind: .home, rooms: rooms, scenes: scenes))
        }
        return places
    }

    /// Fresh readings from the room's sensors; nil when it has none.
    private func conditions(in room: HMRoom) async -> RoomConditions? {
        var conditions = RoomConditions(updated: Date())
        var found = false
        for characteristic in room.accessories.flatMap(\.services).flatMap(\.characteristics) {
            let type = characteristic.characteristicType
            guard [HMCharacteristicTypeCurrentTemperature, HMCharacteristicTypeCurrentRelativeHumidity, HMCharacteristicTypeCarbonDioxideLevel,
                   HMCharacteristicTypeAirQuality, HMCharacteristicTypeCurrentLightLevel].contains(type) else { continue }
            try? await characteristic.readValue()
            guard let number = characteristic.value as? NSNumber else { continue }
            found = true
            switch type {
            case HMCharacteristicTypeCurrentTemperature: conditions.temperatureCelsius = number.doubleValue
            case HMCharacteristicTypeCurrentRelativeHumidity: conditions.humidityPercent = number.doubleValue
            case HMCharacteristicTypeCarbonDioxideLevel: conditions.carbonDioxidePPM = number.doubleValue
            case HMCharacteristicTypeAirQuality: conditions.airQualityIndex = number.intValue
            default: conditions.lightLux = number.doubleValue
            }
        }
        return found ? conditions : nil
    }

    /// Scenes that touch locks, doors, windows, security systems or cameras
    /// are never offered or run from Anurja (spec 13, home security).
    private static let protectedServices: Set<String> = [
        HMServiceTypeLockMechanism, HMServiceTypeLockManagement, HMServiceTypeGarageDoorOpener, HMServiceTypeDoor,
        HMServiceTypeWindow, HMServiceTypeSecuritySystem, HMServiceTypeCameraControl, HMServiceTypeCameraRTPStreamManagement, HMServiceTypeDoorbell
    ]

    private static func isSafe(_ scene: HMActionSet) -> Bool {
        scene.actions.allSatisfy { action in
            guard let write = action as? HMCharacteristicWriteAction<NSCopying> else { return false }
            return !protectedServices.contains(write.characteristic.service?.serviceType ?? "")
        }
    }

    func run(sceneID: String, placeID: String) async throws {
        guard let home = manager?.homes.first(where: { $0.uniqueIdentifier.uuidString == placeID }),
              let scene = home.actionSets.first(where: { $0.uniqueIdentifier.uuidString == sceneID }), Self.isSafe(scene) else {
            throw CocoaError(.featureUnsupported)
        }
        try await home.executeActionSet(scene)
    }
}

// MARK: - Equipment tags (spec 8.1)

/// NFC tags on gym equipment, read and written as an NDEF URI record, and
/// QR scanning with the camera.
@MainActor
final class EquipmentTags: EquipmentTagService {
    var canScanQR: Bool { DataScannerViewController.isSupported }
    var canReadNFC: Bool { NFCNDEFReaderSession.readingAvailable }
    var canWriteNFC: Bool { NFCNDEFReaderSession.readingAvailable }

    private var session: NFCTagSession?

    func readNFCTag() async throws -> String {
        try await run(NFCTagSession(writing: nil))
    }

    func writeNFCTag(_ payload: String) async throws {
        _ = try await run(NFCTagSession(writing: payload))
    }

    private func run(_ tagSession: NFCTagSession) async throws -> String {
        session = tagSession
        defer { session = nil }
        return try await tagSession.start()
    }
}

/// One NFC scan. Core NFC calls back on the main queue.
private final class NFCTagSession: NSObject, NFCNDEFReaderSessionDelegate, @unchecked Sendable {
    private let payload: String?
    private var continuation: CheckedContinuation<String, Error>?
    private var session: NFCNDEFReaderSession?

    init(writing payload: String?) {
        self.payload = payload
    }

    func start() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: false)
            session.alertMessage = payload == nil ? String(localized: "Hold the top of your iPhone near the tag on the machine.") : String(localized: "Hold the top of your iPhone near the tag to write it.")
            self.session = session
            session.begin()
        }
    }

    private func finish(_ result: Result<String, Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        finish(.failure(error))
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first else { return }
        session.connect(to: tag) { [self] error in
            if let error {
                session.invalidate(errorMessage: String(localized: "The tag did not respond. Try again."))
                finish(.failure(error))
                return
            }
            if let payload {
                guard let record = NFCNDEFPayload.wellKnownTypeURIPayload(string: payload) else {
                    session.invalidate(errorMessage: String(localized: "This code cannot be written to a tag."))
                    finish(.failure(CocoaError(.featureUnsupported)))
                    return
                }
                tag.writeNDEF(NFCNDEFMessage(records: [record])) { [self] error in
                    if let error {
                        session.invalidate(errorMessage: String(localized: "The tag could not be written. It may be locked."))
                        finish(.failure(error))
                    } else {
                        session.alertMessage = String(localized: "Tag written.")
                        session.invalidate()
                        finish(.success(payload))
                    }
                }
            } else {
                tag.readNDEF { [self] message, error in
                    let text = message?.records.lazy.compactMap { $0.wellKnownTypeURIPayload()?.absoluteString ?? $0.wellKnownTypeTextPayload().0 }.first
                    if let text {
                        session.invalidate()
                        finish(.success(text))
                    } else {
                        session.invalidate(errorMessage: String(localized: "This tag has no Anurja code."))
                        finish(.failure(error ?? CocoaError(.fileReadCorruptFile)))
                    }
                }
            }
        }
    }
}

/// The camera view that reads a machine's QR code.
struct QRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced,
                                                recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let value = barcode.payloadStringValue {
                    onCode(value)
                    return
                }
            }
        }
    }
}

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
        if let data = UserDefaults.standard.data(forKey: Self.sourcesKey), let saved = try? JSONDecoder().decode([DataSource].self, from: data) {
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
            add(DataSource(id: "healthkit", name: String(localized: "Apple Health"), route: .healthKit, isPrimary: sources.isEmpty, lastSync: Date(),
                           types: Dictionary(uniqueKeysWithValues: VitalKind.allCases.map { ($0, DataTypeSetting()) })))
            return true
        case .bluetoothHeartRate:
            guard let sensor = await findHeartRateSensor() else { return false }
            sensors[sensor.identifier] = sensor
            sensor.delegate = self
            central?.connect(sensor)
            add(DataSource(id: "ble." + sensor.identifier.uuidString, name: sensor.name ?? String(localized: "Heart rate sensor"), route: .bluetoothHeartRate,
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
        if sourceID.hasPrefix("ble."), let id = UUID(uuidString: String(sourceID.dropFirst(4))), let sensor = sensors.removeValue(forKey: id) {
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
        let ids = sources.filter { $0.route == .bluetoothHeartRate }.compactMap { UUID(uuidString: String($0.id.dropFirst(4))) }
        for sensor in central.retrievePeripherals(withIdentifiers: ids) {
            sensors[sensor.identifier] = sensor
            sensor.delegate = self
            central.connect(sensor)
        }
    }

    private func received(_ data: Data, from sensor: CBPeripheral) {
        let id = "ble." + sensor.identifier.uuidString
        guard let bpm = BluetoothMeasurement.heartRate(data),
              let index = sources.firstIndex(where: { $0.id == id }), sources[index].types[.heartRate]?.isEnabled != false else { return }
        let point = HeartRatePoint(date: Date(), bpm: Double(bpm))
        guard WearableNormalizer.flagQuality([VitalSample(kind: .heartRate, value: point.bpm, date: point.date, sourceID: id)]).first?.isLowQuality == false else { return }
        if (sources[index].lastSync.map { point.date.timeIntervalSince($0) > 60 }) ?? true { sources[index].lastSync = point.date }
        onHeartRate?(point)
    }
}

extension DeviceConnections: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            let on = central.state == .poweredOn
            if central.state != .unknown && central.state != .resetting {
                poweredOn.forEach { $0.resume(returning: on) }
                poweredOn = []
            }
            if on { reconnectSaved() }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        MainActor.assumeIsolated { foundSensor(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.heartRateService])
    }

    /// A sensor out of range reconnects when it comes back.
    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            if sensors[peripheral.identifier] != nil { central.connect(peripheral) }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == Self.heartRateService {
            peripheral.discoverCharacteristics([Self.heartRateMeasurement], for: service)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.heartRateMeasurement {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        MainActor.assumeIsolated { received(data, from: peripheral) }
    }
}
