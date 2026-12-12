import Foundation
import SwiftData

// Local storage (spec 10.4 "local save first"). Each domain value is kept
// as its Codable JSON under a kind and a key, so the domain types stay plain
// structs shared with the watch, widgets and tests. Saving the same key twice
// replaces the record, which makes every save idempotent.

public enum AnurjaSchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)
    public static var models: [any PersistentModel.Type] { [StoredItem.self] }

    /// No unique constraints and every property defaulted, as CloudKit
    /// mirroring requires, should it be turned on later.
    @Model
    public final class StoredItem {
        public var kind: String = ""
        public var key: String = ""
        public var date: Date = Date.distantPast
        public var payload: Data = Data()
        public var updated: Date = Date.distantPast

        public init(kind: String, key: String, date: Date, payload: Data) {
            self.kind = kind
            self.key = key
            self.date = date
            self.payload = payload
            self.updated = Date()
        }
    }
}

public typealias StoredItem = AnurjaSchemaV1.StoredItem

/// Add a new `VersionedSchema` and a stage here whenever `StoredItem` changes.
/// Changes inside a payload are handled by Codable defaults instead.
public enum AnurjaMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [AnurjaSchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}

@MainActor
public final class SwiftDataStore: WorkoutRepository, ProfileStore, NutritionRepository, SyncableStore {
    typealias Kind = StoreKind

    public let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// `inMemory` is for tests and previews. On iOS the store file is
    /// protected until the device is first unlocked after a restart, so
    /// background Health delivery can still save.
    public init(inMemory: Bool = false) throws {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            let folder = URL.applicationSupportDirectory.appending(path: "Anurja", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            #if os(iOS) || os(watchOS)
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: folder.path)
            #endif
            configuration = ModelConfiguration(url: folder.appending(path: "Anurja.store"), cloudKitDatabase: .none)
        }
        container = try ModelContainer(
            for: Schema(versionedSchema: AnurjaSchemaV1.self), migrationPlan: AnurjaMigrationPlan.self,
            configurations: configuration)
    }

    // MARK: Generic

    private func items(_ kind: Kind) -> [StoredItem] {
        let raw = kind.rawValue
        let descriptor = FetchDescriptor<StoredItem>(
            predicate: #Predicate { $0.kind == raw }, sortBy: [SortDescriptor(\.date, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    private func item(_ kind: Kind, key: String) -> StoredItem? {
        let raw = kind.rawValue
        var descriptor = FetchDescriptor<StoredItem>(predicate: #Predicate { $0.kind == raw && $0.key == key })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func values<T: Decodable>(_ kind: Kind, as type: T.Type) -> [T] {
        items(kind).compactMap { try? decoder.decode(T.self, from: $0.payload) }
    }

    private func put<T: Encodable>(_ value: T, kind: Kind, key: String, date: Date) {
        guard let payload = try? encoder.encode(value) else { return }
        if let existing = item(kind, key: key) {
            existing.payload = payload
            existing.date = date
            existing.updated = Date()
        } else {
            context.insert(StoredItem(kind: kind.rawValue, key: key, date: date, payload: payload))
        }
        save()
    }

    private func remove(_ kind: Kind, key: String) {
        if let existing = item(kind, key: key) { context.delete(existing) }
        save()
    }

    private func removeAll(_ kinds: [Kind]) {
        for kind in kinds { items(kind).forEach(context.delete) }
        save()
    }

    private func save() {
        do { try context.save() } catch { context.rollback() }
    }

    /// Everything stored, for the export-my-data file (spec 10.4, 13).
    public func exportAll() -> [String: [Data]] {
        Dictionary(grouping: (try? context.fetch(FetchDescriptor<StoredItem>())) ?? []) { $0.kind }.mapValues {
            $0.map(\.payload)
        }
    }

    // MARK: WorkoutRepository

    public func workouts() -> [Workout] { values(.workout, as: Workout.self) }
    public func save(_ workout: Workout) {
        put(workout, kind: .workout, key: workout.id.uuidString, date: workout.start)
    }
    public func delete(id: UUID) { remove(.workout, key: id.uuidString) }

    public func deleteAllWorkouts() { removeAll([.workout]) }

    // MARK: ProfileStore

    public func load() -> UserProfile? { values(.profile, as: UserProfile.self).first }
    public func save(_ profile: UserProfile) { put(profile, kind: .profile, key: "me", date: Date()) }
    public func clear() { removeAll([.profile]) }

    // MARK: NutritionRepository

    public func meals() -> [MealEntry] { values(.meal, as: MealEntry.self) }
    public func save(_ meal: MealEntry) { put(meal, kind: .meal, key: meal.id.uuidString, date: meal.date) }
    public func deleteMeal(id: UUID) { remove(.meal, key: id.uuidString) }
    public func water() -> [WaterEntry] { values(.water, as: WaterEntry.self) }
    public func add(_ water: WaterEntry) { put(water, kind: .water, key: water.id.uuidString, date: water.date) }
    public func savedMeals() -> [MealEntry] { values(.favourite, as: MealEntry.self) }

    public func saveAsFavourite(_ meal: MealEntry) {
        guard !savedMeals().contains(where: { $0.name == meal.name && $0.servings == meal.servings }) else { return }
        put(meal, kind: .favourite, key: Self.favouriteKey(meal), date: meal.date)
    }

    public static func favouriteKey(_ meal: MealEntry) -> String { "\(meal.name)|\(meal.servings)" }

    public func deleteAllNutrition() { removeAll([.meal, .favourite, .water]) }

    // MARK: SyncableStore

    public func record(kind: StoreKind, key: String) -> (date: Date, payload: Data)? {
        item(kind, key: key).map { ($0.date, $0.payload) }
    }

    public func keys() -> [(kind: StoreKind, key: String)] {
        ((try? context.fetch(FetchDescriptor<StoredItem>())) ?? []).compactMap { item in
            StoreKind(rawValue: item.kind).map { ($0, item.key) }
        }
    }

    public func applyRemote(kind: StoreKind, key: String, date: Date, payload: Data) {
        if let existing = item(kind, key: key) {
            existing.payload = payload
            existing.date = date
            existing.updated = Date()
        } else {
            context.insert(StoredItem(kind: kind.rawValue, key: key, date: date, payload: payload))
        }
        save()
    }

    public func deleteRemote(kind: StoreKind, key: String) { remove(kind, key: key) }

    /// Wipes the whole store (spec 13, delete my data).
    public func deleteAllData() {
        try? context.delete(model: StoredItem.self)
        save()
    }
}
