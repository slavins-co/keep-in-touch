//
//  CoreDataStack.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Combine
import CoreData

enum CoreDataStackError: LocalizedError {
    case appGroupUnavailableAfterMigration

    var errorDescription: String? {
        switch self {
        case .appGroupUnavailableAfterMigration:
            return "App Group container is unavailable, but this install has previously migrated to it. Refusing to silently open an empty default-location store. Check entitlements."
        }
    }
}

/// `@unchecked Sendable`: `NSPersistentContainer` is thread-safe, and the
/// mutable load/migration flags (`loadError`, `isLoaded`, `migrationFailed`)
/// are written only during init and the user-confirmed `resetStore` (both on
/// the main startup path), then read benignly. Contexts are confined to their
/// own queues by callers via `perform`/`performAndWait`.
final class CoreDataStack: ObservableObject, @unchecked Sendable {
    /// The process-wide store. Under `-uiTesting` it is a seeded in-memory
    /// store, so every view model's `AppDependencies.shared` default, the
    /// injected environment and background contexts all read and write the
    /// same store, and tests never touch the real one (#440).
    static let shared = CoreDataStack.forLaunch(arguments: ProcessInfo.processInfo.arguments)

    /// Launch argument that gives tests a throwaway store. UI tests pass it
    /// themselves; unit tests get it from the scheme's test action.
    static let uiTestingArgument = "-uiTesting"

    static func forLaunch(arguments: [String]) -> CoreDataStack {
        arguments.contains(uiTestingArgument)
            // Seeded like a fresh install, so onboarding can complete. A fresh
            // install is never grandfathered, so in Debug and Release seeding
            // writes no Pro cache; the Beta configuration caches Pro, as a
            // real Beta install would.
            ? CoreDataStack(inMemory: true, shouldSeedDefaults: true)
            : CoreDataStack()
    }

    /// Set once the app has successfully opened the persistent store at the
    /// App Group location. If this is `true` on a subsequent launch but the
    /// App Group container is unavailable (e.g. entitlement regression), we
    /// hard-fail rather than silently opening an empty default-location store
    /// and appearing to have lost the user's data.
    private static let hasMigratedToAppGroupKey = "hasMigratedToAppGroup"

    enum StoreURLResolution: Equatable {
        case useGroupURL(URL)
        case fallbackToDefault
        case hardFail
    }

    static func resolveStoreURL(
        groupStoreURL: URL?,
        hasPreviouslyMigrated: Bool
    ) -> StoreURLResolution {
        if let groupStoreURL {
            return .useGroupURL(groupStoreURL)
        }
        if hasPreviouslyMigrated {
            return .hardFail
        }
        return .fallbackToDefault
    }

    let container: NSPersistentContainer
    private let shouldSeedDefaults: Bool
    private(set) var loadError: Error?
    private(set) var isLoaded = false
    @Published private(set) var migrationFailed = false

    var viewContext: NSManagedObjectContext {
        container.viewContext
    }

    static func make(inMemory: Bool, shouldSeedDefaults: Bool) -> CoreDataStack {
        CoreDataStack(inMemory: inMemory, shouldSeedDefaults: shouldSeedDefaults)
    }

    /// A seeded store at a path of the caller's choosing, for tests that need
    /// a real file to damage.
    static func make(storeURL: URL) -> CoreDataStack {
        CoreDataStack(storeURL: storeURL)
    }

    private init(inMemory: Bool = false, storeURL: URL? = nil, shouldSeedDefaults: Bool = true) {
        self.shouldSeedDefaults = shouldSeedDefaults
        container = NSPersistentContainer(name: "StayInTouch")

        var didUseGroupURL = false

        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        } else if let storeURL {
            container.persistentStoreDescriptions.first?.url = storeURL
        } else {
            let resolution = Self.resolveStoreURL(
                groupStoreURL: AppGroup.coreDataStoreURL,
                hasPreviouslyMigrated: UserDefaults.standard.bool(forKey: Self.hasMigratedToAppGroupKey)
            )

            switch resolution {
            case .useGroupURL(let groupStoreURL):
                if let legacyURL = CoreDataStoreMigrator.legacyStoreURL() {
                    do {
                        let migrated = try CoreDataStoreMigrator.migrateIfNeeded(
                            legacyURL: legacyURL,
                            targetURL: groupStoreURL
                        )
                        if migrated {
                            AppLogger.logInfo(
                                "Migrated Core Data store from legacy default location to App Group container",
                                category: AppLogger.coreData
                            )
                        }
                    } catch {
                        AppLogger.logError(
                            error,
                            category: AppLogger.coreData,
                            context: "CoreDataStack.storeMigration"
                        )
                        self.loadError = error
                        self.isLoaded = false
                        self.migrationFailed = true
                        NotificationCenter.default.post(name: .coreDataMigrationFailed, object: error)
                        return
                    }
                }
                container.persistentStoreDescriptions.first?.url = groupStoreURL
                didUseGroupURL = true

            case .hardFail:
                let error = CoreDataStackError.appGroupUnavailableAfterMigration
                AppLogger.logError(
                    error,
                    category: AppLogger.coreData,
                    context: "CoreDataStack.appGroupUnavailableAfterMigration"
                )
                self.loadError = error
                self.isLoaded = false
                self.migrationFailed = true
                NotificationCenter.default.post(name: .coreDataMigrationFailed, object: error)
                return

            case .fallbackToDefault:
                AppLogger.logWarning(
                    "App Group container unavailable; falling back to default store location",
                    category: AppLogger.coreData
                )
            }
        }

        let description = container.persistentStoreDescriptions.first
        description?.shouldMigrateStoreAutomatically = true
        description?.shouldInferMappingModelAutomatically = true
        description?.setOption(
            FileProtectionType.completeUntilFirstUserAuthentication.rawValue as NSString,
            forKey: NSPersistentStoreFileProtectionKey
        )

        container.loadPersistentStores { [weak self] _, error in
            guard let self else { return }

            if let error = error as NSError? {
                AppLogger.logError(error, category: AppLogger.coreData, context: "CoreDataStack.loadPersistentStores")
                self.loadError = error
                self.isLoaded = false
                self.migrationFailed = true
                NotificationCenter.default.post(name: .coreDataMigrationFailed, object: error)
                return
            }

            self.isLoaded = true
            if didUseGroupURL {
                let defaults = UserDefaults.standard
                if !defaults.bool(forKey: Self.hasMigratedToAppGroupKey) {
                    defaults.set(true, forKey: Self.hasMigratedToAppGroupKey)
                }
            }
            self.seedDefaultsIfNeeded()
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    /// False when this build is missing the App Group. The next launch would
    /// refuse the database a reset creates, so anything entered in it would be
    /// out of reach (#550).
    var canReset: Bool { Self.canReset(after: loadError) }

    static func canReset(after loadError: Error?) -> Bool {
        loadError as? CoreDataStackError != .appGroupUnavailableAfterMigration
    }

    /// Deletes the persistent store and recreates it. Only call after explicit user confirmation.
    func resetStore() {
        guard let description = container.persistentStoreDescriptions.first,
              let storeURL = description.url else { return }

        AppLogger.logWarning("User confirmed store reset — deleting persistent store", category: AppLogger.coreData)

        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
        do {
            // Empties the database in place. Deleting the file while the
            // widget has it open makes the new store's first save fail (#542).
            try container.persistentStoreCoordinator.destroyPersistentStore(
                at: storeURL,
                type: .sqlite,
                options: description.options
            )
        } catch {
            AppLogger.logError(error, category: AppLogger.coreData, context: "CoreDataStack.resetStore.destroy")
            // SQLite can't open the file at all, so remove it and its log.
            for suffix in CoreDataStoreMigrator.sqliteSidecarSuffixes {
                try? FileManager.default.removeItem(atPath: storeURL.path + suffix)
            }
        }

        container.loadPersistentStores { [weak self] _, retryError in
            guard let self else { return }
            if let retryError = retryError {
                AppLogger.logError(retryError, category: AppLogger.coreData, context: "CoreDataStack.resetStore.retry")
                self.loadError = retryError
                self.isLoaded = false
            } else {
                AppLogger.logInfo("Successfully recreated store after user-confirmed reset", category: AppLogger.coreData)
                self.isLoaded = true
                self.migrationFailed = false
                self.loadError = nil
                self.seedDefaultsIfNeeded()
                // Screens built before this hold what they couldn't read (#544).
                NotificationCenter.default.post(name: .dataDidErase, object: nil)
            }
        }
    }

    /// The database from before the App Group move, in case its cleanup
    /// failed. Nil unless the App Group store is the one in use: without it,
    /// that path is the live store.
    var leftoverLegacyStoreURL: URL? {
        guard let groupURL = AppGroup.coreDataStoreURL,
              container.persistentStoreDescriptions.first?.url == groupURL else { return nil }
        return CoreDataStoreMigrator.legacyStoreURL()
    }

    static var preview: CoreDataStack {
        CoreDataStack(inMemory: true, shouldSeedDefaults: false)
    }

    func newBackgroundContext() -> NSManagedObjectContext {
        container.newBackgroundContext()
    }

    func saveViewContext() throws {
        let context = container.viewContext
        if context.hasChanges {
            try context.save()
        }
    }

    /// Analytics were on by default before the app asked (#570). Whoever was
    /// never asked goes to off, so the Settings switch shows what happens.
    private static func turnOffUnansweredAnalytics(in repository: AppSettingsRepository) throws {
        guard var settings = repository.fetch(), settings.analyticsEnabled, !settings.analyticsAnswered else { return }
        settings.analyticsEnabled = false
        try repository.save(settings)
    }

    private func seedDefaultsIfNeeded() {
        guard shouldSeedDefaults else { return }

        do {
            let context = container.newBackgroundContext()
            let seeder = DefaultDataSeeder(context: context)
            try seeder.seedIfNeeded()
            AppLogger.logInfo("Successfully seeded default data", category: AppLogger.coreData)

            // The AppSettings row now exists (freshly seeded or pre-existing).
            // Evaluate the one-time Pro grandfather decision and refresh the App
            // Group entitlement cache. See #351.
            let settingsRepository = CoreDataAppSettingsRepository(context: context)
            EntitlementBootstrap(settingsRepository: settingsRepository).run()
            try Self.turnOffUnansweredAnalytics(in: settingsRepository)
        } catch {
            AppLogger.logError(error, category: AppLogger.coreData, context: "CoreDataStack.seedDefaults")
            AppLogger.logWarning("App will continue without default groups/tags. User can create them manually.", category: AppLogger.coreData)
        }
    }
}
