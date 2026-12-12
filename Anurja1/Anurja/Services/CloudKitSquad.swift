import AnurjaKit
import AuthenticationServices
import CloudKit
import Foundation
import Observation

/// The coach's side: athletes who accepted to share appear as zones in the
/// coach's shared database, each holding one summary record.
@MainActor
final class CloudKitSquad: SquadService {
    private static let acceptedKey = "squad.hasAcceptedShares"
    private lazy var container = CKContainer(identifier: CloudConfig.containerID)

    func athletes() async -> [AthleteSummary] {
        guard UserDefaults.standard.bool(forKey: Self.acceptedKey) else { return [] }
        let database = container.sharedCloudDatabase
        guard let zones = try? await database.allRecordZones() else { return [] }
        var athletes: [AthleteSummary] = []
        for zone in zones {
            let id = CKRecord.ID(recordName: CloudConfig.summaryRecordName, zoneID: zone.zoneID)
            if let record = try? await database.record(for: id), let payload = record["payload"] as? Data,
                let summary = try? JSONDecoder().decode(AthleteSummary.self, from: payload) {
                athletes.append(summary)
            }
        }
        return athletes.sorted { $0.name < $1.name }
    }

    func accept(_ metadata: CKShare.Metadata) async -> Bool {
        do {
            _ = try await container.accept(metadata)
            UserDefaults.standard.set(true, forKey: Self.acceptedKey)
            // A silent push when any shared athlete's summary changes.
            let subscription = CKDatabaseSubscription(subscriptionID: "shared-athletes")
            let info = CKSubscription.NotificationInfo()
            info.shouldSendContentAvailable = true
            subscription.notificationInfo = info
            _ = try? await container.sharedCloudDatabase.save(subscription)
            return true
        } catch {
            return false
        }
    }
}
