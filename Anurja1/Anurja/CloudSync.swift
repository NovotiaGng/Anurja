import AnurjaKit
import AuthenticationServices
import CloudKit
import Foundation
import Observation

enum CloudConfig {
    static let containerID = "iCloud.com.novotia.anurja"
    static let privateZoneName = "Anurja"
    static let coachZonePrefix = "coach-"
    static let summaryRecordName = "summary"
    static let appleUserKey = "appleUserID"
}

/// The person's own data in their private iCloud database through
/// CKSyncEngine (queued, retried, one record per local item, so a repeated
/// upload replaces rather than duplicates), plus one shared zone per coach
/// holding only the summary they were allowed to see (spec 10.4, 11.7, 13).
///
/// CloudKit is touched only after the person signs in with Apple and turns
/// syncing on, or invites a coach.
@MainActor
@Observable
final class CloudKitSync: SyncService {
    private(set) var state: SyncState = .notSignedIn
    private(set) var shares: [CoachShare] = []
    private(set) var accountName: String?
    private(set) var isSyncEnabled = false
    @ObservationIgnored var onRemoteChange: (() -> Void)?

    @ObservationIgnored private let store: any SyncableStore
    @ObservationIgnored private var engine: CKSyncEngine?
    @ObservationIgnored private var container: CKContainer?
    @ObservationIgnored private var saved = SavedState()
    @ObservationIgnored private var lastSummary: AthleteSummary?

    private var zoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: CloudConfig.privateZoneName) }

    /// Kept between launches next to the store, protected like it.
    private struct SavedState: Codable {
        var engineState: CKSyncEngine.State.Serialization?
        /// Server change tags per record, so saves update rather than clash.
        var systemFields: [String: Data] = [:]
        var shares: [CoachShare] = []
        var accountName: String?
        var isSyncEnabled = false
        var lastSync: Date?
    }

    private static var stateURL: URL {
        URL.applicationSupportDirectory.appending(path: "Anurja/sync-state.json")
    }

    init(store: any SyncableStore) {
        self.store = store
        if let data = try? Data(contentsOf: Self.stateURL), let decoded = try? JSONDecoder().decode(SavedState.self, from: data) {
            saved = decoded
        }
        shares = saved.shares
        accountName = Keychain.read(CloudConfig.appleUserKey) == nil ? nil : (saved.accountName ?? String(localized: "Signed in with Apple"))
        isSyncEnabled = saved.isSyncEnabled && accountName != nil
        if isSyncEnabled { startEngine() }
        Task { await checkAppleCredential() }
    }

    var shareContainer: CKContainer? { accountName == nil ? nil : cloudContainer() }

    private func cloudContainer() -> CKContainer {
        if let container { return container }
        let made = CKContainer(identifier: CloudConfig.containerID)
        container = made
        return made
    }

    // MARK: Account

    func signedIn(userID: String, name: String?) {
        Keychain.write(userID, for: CloudConfig.appleUserKey)
        accountName = name ?? String(localized: "Signed in with Apple")
        saved.accountName = accountName
        persist()
    }

    /// Stops syncing on this device. Data already in iCloud stays there
    /// until the person deletes it.
    func signOut() {
        Keychain.delete(CloudConfig.appleUserKey)
        stopEngine()
        accountName = nil
        saved.accountName = nil
        persist()
    }

    /// The person can withdraw Anurja's Sign in with Apple access in
    /// Settings; then this device stops syncing.
    private func checkAppleCredential() async {
        guard let userID = Keychain.read(CloudConfig.appleUserKey) else { return }
        let state: ASAuthorizationAppleIDProvider.CredentialState = await withCheckedContinuation { continuation in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID: userID) { state, _ in continuation.resume(returning: state) }
        }
        if state == .revoked || state == .notFound { signOut() }
    }

    func setSyncEnabled(_ enabled: Bool) async {
        guard enabled else {
            stopEngine()
            persist()
            return
        }
        guard accountName != nil, (try? await cloudContainer().accountStatus()) == .available else {
            state = .notSignedIn
            return
        }
        isSyncEnabled = true
        saved.isSyncEnabled = true
        startEngine()
        engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
        engine?.state.add(pendingRecordZoneChanges: store.keys().map { .saveRecord(recordID(kind: $0.kind, key: $0.key)) })
        updateState()
        persist()
    }

    private func startEngine() {
        guard engine == nil else { return }
        let configuration = CKSyncEngine.Configuration(database: cloudContainer().privateCloudDatabase, stateSerialization: saved.engineState, delegate: self)
        engine = CKSyncEngine(configuration)
        updateState()
    }

    private func stopEngine() {
        engine = nil
        isSyncEnabled = false
        saved.isSyncEnabled = false
        state = .notSignedIn
    }

    // MARK: Changes

    func enqueueSave(kind: StoreKind, key: String) {
        engine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID(kind: kind, key: key))])
        updateState()
    }

    func enqueueDeletion(kind: StoreKind, key: String) {
        let id = recordID(kind: kind, key: key)
        saved.systemFields[id.recordName] = nil
        engine?.state.add(pendingRecordZoneChanges: [.deleteRecord(id)])
        updateState()
    }

    /// Record names are the kind plus the key in URL-safe base64, so any key
    /// (a favourite meal's name, say) is a valid CloudKit name.
    private func recordID(kind: StoreKind, key: String) -> CKRecord.ID {
        let encoded = Data(key.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return CKRecord.ID(recordName: "\(kind.rawValue).\(encoded)", zoneID: zoneID)
    }

    private func makeRecord(_ id: CKRecord.ID) -> CKRecord? {
        guard let kindName = id.recordName.split(separator: ".").first, let kind = StoreKind(rawValue: String(kindName)),
              let key = keyOf(id), let local = store.record(kind: kind, key: key) else { return nil }
        let record = saved.systemFields[id.recordName].flatMap(Self.decodeSystemFields) ?? CKRecord(recordType: "Item", recordID: id)
        record["kind"] = kind.rawValue
        record["key"] = key
        record["date"] = local.date
        record["payload"] = local.payload
        return record
    }

    private func apply(_ record: CKRecord) {
        guard record.recordID.zoneID == zoneID, let kindName = record["kind"] as? String, let kind = StoreKind(rawValue: kindName),
              let key = record["key"] as? String, let payload = record["payload"] as? Data else { return }
        store.applyRemote(kind: kind, key: key, date: record["date"] as? Date ?? Date(), payload: payload)
        saved.systemFields[record.recordID.recordName] = Self.encodeSystemFields(record)
    }

    private static func encodeSystemFields(_ record: CKRecord) -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }

    private static func decodeSystemFields(_ data: Data) -> CKRecord? {
        guard let coder = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }

    private func updateState() {
        guard let engine else {
            state = .notSignedIn
            return
        }
        let pending = engine.state.pendingRecordZoneChanges.count
        state = pending > 0 ? .pending(count: pending) : .idle(lastSync: saved.lastSync)
    }

    private func persist() {
        saved.shares = shares
        guard let data = try? JSONEncoder().encode(saved) else { return }
        try? FileManager.default.createDirectory(at: Self.stateURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: Self.stateURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    // MARK: Coach sharing

    func prepareShare(name: String, role: CoachRole) async throws -> CKShare {
        let database = cloudContainer().privateCloudDatabase
        let zone = CKRecordZone(zoneName: CloudConfig.coachZonePrefix + UUID().uuidString)
        _ = try await database.modifyRecordZones(saving: [zone], deleting: [])
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = String(localized: "Anurja training data")
        share.publicPermission = .none
        _ = try await database.modifyRecords(saving: [share], deleting: [])
        let coach = CoachShare(id: zone.zoneID.zoneName, name: name, role: role, sharedTypes: [], sharesWorkouts: false, sharesNutrition: false, since: Date())
        shares.append(coach)
        persist()
        if let lastSummary { await publish(lastSummary, to: [coach]) }
        return share
    }

    func publish(_ summary: AthleteSummary) async {
        lastSummary = summary
        await publish(summary, to: shares)
    }

    private func publish(_ summary: AthleteSummary, to coaches: [CoachShare]) async {
        guard !coaches.isEmpty else { return }
        let database = cloudContainer().privateCloudDatabase
        let records = coaches.compactMap { coach -> CKRecord? in
            guard let payload = try? JSONEncoder().encode(summary.filtered(for: coach)) else { return nil }
            let record = CKRecord(recordType: "AthleteSummary", recordID: CKRecord.ID(recordName: CloudConfig.summaryRecordName, zoneID: CKRecordZone.ID(zoneName: coach.id)))
            record["payload"] = payload
            return record
        }
        // The latest summary always wins, so overwrite without a change tag.
        _ = try? await database.modifyRecords(saving: records, deleting: [], savePolicy: .allKeys, atomically: false)
    }

    func update(_ share: CoachShare) {
        guard let index = shares.firstIndex(where: { $0.id == share.id }) else { return }
        shares[index] = share
        persist()
        if let lastSummary { Task { await publish(lastSummary, to: [share]) } }
    }

    /// Deleting the share ends the coach's access at once. With
    /// `deleteSharedData`, the zone and the summary in it are deleted too.
    func revoke(shareID: String, deleteSharedData: Bool) async {
        let database = cloudContainer().privateCloudDatabase
        let zoneID = CKRecordZone.ID(zoneName: shareID)
        if deleteSharedData {
            _ = try? await database.modifyRecordZones(saving: [], deleting: [zoneID])
        } else {
            _ = try? await database.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)])
        }
        shares.removeAll { $0.id == shareID }
        persist()
    }

    func deleteAllCloudData() async {
        let hadCloud = isSyncEnabled || !shares.isEmpty || container != nil
        let zones = [zoneID] + shares.map { CKRecordZone.ID(zoneName: $0.id) }
        stopEngine()
        if hadCloud {
            _ = try? await cloudContainer().privateCloudDatabase.modifyRecordZones(saving: [], deleting: zones)
        }
        shares = []
        saved = SavedState(accountName: saved.accountName)
        lastSummary = nil
        persist()
    }
}

extension CloudKitSync: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let update):
            saved.engineState = update.stateSerialization
            persist()
        case .accountChange(let change):
            switch change.changeType {
            case .signIn:
                break
            case .signOut, .switchAccounts:
                // Another iCloud account: stop, and never mix two people's data.
                saved.engineState = nil
                saved.systemFields = [:]
                stopEngine()
                persist()
            @unknown default:
                break
            }
        case .fetchedDatabaseChanges(let changes):
            // The private zone was deleted elsewhere (delete my data on
            // another device): stop syncing here rather than re-upload.
            if changes.deletions.contains(where: { $0.zoneID == zoneID }) {
                saved.engineState = nil
                saved.systemFields = [:]
                stopEngine()
                persist()
            }
        case .fetchedRecordZoneChanges(let changes):
            changes.modifications.forEach { apply($0.record) }
            for deletion in changes.deletions where deletion.recordID.zoneID == zoneID {
                guard let kindName = deletion.recordID.recordName.split(separator: ".").first, let kind = StoreKind(rawValue: String(kindName)) else { continue }
                saved.systemFields[deletion.recordID.recordName] = nil
                if let key = keyOf(deletion.recordID) { store.deleteRemote(kind: kind, key: key) }
            }
            if !changes.modifications.isEmpty || !changes.deletions.isEmpty { onRemoteChange?() }
        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords { saved.systemFields[record.recordID.recordName] = Self.encodeSystemFields(record) }
            for failure in sent.failedRecordSaves {
                let id = failure.record.recordID
                switch failure.error.code {
                case .serverRecordChanged:
                    // This device's copy wins: keep the server's change tag and send again.
                    if let server = failure.error.serverRecord { saved.systemFields[id.recordName] = Self.encodeSystemFields(server) }
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                case .zoneNotFound:
                    syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneID))])
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                case .unknownItem:
                    saved.systemFields[id.recordName] = nil
                    syncEngine.state.add(pendingRecordZoneChanges: [.saveRecord(id)])
                default:
                    // Network and quota errors are retried by the engine.
                    break
                }
            }
            persist()
        case .willFetchChanges, .willSendChanges:
            state = .syncing
        case .didFetchChanges, .didSendChanges:
            saved.lastSync = Date()
            updateState()
        default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { id in
            await self.makeRecord(id)
        }
    }

    private func keyOf(_ id: CKRecord.ID) -> String? {
        guard let dot = id.recordName.firstIndex(of: ".") else { return nil }
        var encoded = String(id.recordName[id.recordName.index(after: dot)...]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while encoded.count % 4 != 0 { encoded += "=" }
        return Data(base64Encoded: encoded).flatMap { String(data: $0, encoding: .utf8) }
    }
}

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
