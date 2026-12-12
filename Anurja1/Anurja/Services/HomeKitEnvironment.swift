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
                rooms.append(
                    HomeRoom(
                        id: room.uniqueIdentifier.uuidString, name: room.name, conditions: await conditions(in: room)))
            }
            let scenes = home.actionSets.filter(Self.isSafe).map {
                HomeScene(id: $0.uniqueIdentifier.uuidString, name: $0.name)
            }
            places.append(
                HomePlace(
                    id: home.uniqueIdentifier.uuidString, name: home.name, kind: .home, rooms: rooms, scenes: scenes))
        }
        return places
    }

    /// Fresh readings from the room's sensors; nil when it has none.
    private func conditions(in room: HMRoom) async -> RoomConditions? {
        var conditions = RoomConditions(updated: Date())
        var found = false
        for characteristic in room.accessories.flatMap(\.services).flatMap(\.characteristics) {
            let type = characteristic.characteristicType
            guard
                [
                    HMCharacteristicTypeCurrentTemperature, HMCharacteristicTypeCurrentRelativeHumidity,
                    HMCharacteristicTypeCarbonDioxideLevel,
                    HMCharacteristicTypeAirQuality, HMCharacteristicTypeCurrentLightLevel
                ].contains(type)
            else { continue }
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
        HMServiceTypeWindow, HMServiceTypeSecuritySystem, HMServiceTypeCameraControl,
        HMServiceTypeCameraRTPStreamManagement, HMServiceTypeDoorbell
    ]

    private static func isSafe(_ scene: HMActionSet) -> Bool {
        scene.actions.allSatisfy { action in
            guard let write = action as? HMCharacteristicWriteAction<NSCopying> else { return false }
            return !protectedServices.contains(write.characteristic.service?.serviceType ?? "")
        }
    }

    func run(sceneID: String, placeID: String) async throws {
        guard let home = manager?.homes.first(where: { $0.uniqueIdentifier.uuidString == placeID }),
            let scene = home.actionSets.first(where: { $0.uniqueIdentifier.uuidString == sceneID }), Self.isSafe(scene)
        else {
            throw CocoaError(.featureUnsupported)
        }
        try await home.executeActionSet(scene)
    }
}
