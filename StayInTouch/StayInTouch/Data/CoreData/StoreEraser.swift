//
//  StoreEraser.swift
//  KeepInTouch
//
//  Empties the store for "Erase all data" (#536). Deletes rows instead of the
//  database file: the widget keeps its own connection to that file, and one
//  save means either everything goes or nothing does.
//

import CoreData
import SQLite3

// @unchecked Sendable: context confined to performAndWait (see repository note).
final class StoreEraser: @unchecked Sendable {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    /// Leaves the store as a new install has it: the starter frequencies and
    /// groups, and default settings. On failure nothing is changed.
    func eraseAll() throws {
        try context.performAndWait {
            do {
                // Drop cached rows, so a write from another context can't
                // turn up as a conflict and fail the save.
                context.refreshAllObjects()
                try deleteAll(TouchEventEntity.fetchRequest())
                try deleteAll(PersonEntity.fetchRequest())
                try deleteAll(GroupEntity.fetchRequest())
                try deleteAll(TagEntity.fetchRequest())
                try resetSettings()
                // Saves the deletes, the reset and the starter rows together.
                try DefaultDataSeeder(context: context).seedIfNeeded()
            } catch {
                context.rollback()
                throw RepositoryError.deleteFailed(entity: "Store", id: AppSettings.singletonId, underlying: error)
            }
        }
        compact()
    }

    /// Deleted rows stay readable in the database file and its log until
    /// something overwrites them, and device backups copy both. Rewrites the
    /// file without them and empties the log. Best effort: if the widget is
    /// reading at that moment, the rows are still gone for the app.
    private func compact() {
        guard let url = context.persistentStoreCoordinator?.persistentStores.first?.url,
              url.path != "/dev/null" else { return }
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            AppLogger.logWarning("Could not open the store to compact it after an erase", category: AppLogger.coreData)
            return
        }
        sqlite3_busy_timeout(database, 500)
        if sqlite3_exec(database, "VACUUM; PRAGMA wal_checkpoint(TRUNCATE);", nil, nil, nil) != SQLITE_OK {
            AppLogger.logWarning("Could not compact the store after an erase", category: AppLogger.coreData)
        }
    }

    private func deleteAll<Entity: NSManagedObject>(_ request: NSFetchRequest<Entity>) throws {
        request.includesPropertyValues = false
        try context.fetch(request).forEach(context.delete)
    }

    private func resetSettings() throws {
        let rows = try context.fetch(AppSettingsEntity.fetchRequest())
        guard let row = rows.first else { return }
        row.apply(Self.resetSettings(from: row.toDomain()))
        rows.dropFirst().forEach(context.delete)
    }

    /// New-install settings, except what an erase must not take or undo:
    /// Pro given to people who had the app before it was paid (recorded only
    /// here), and the choice to turn analytics off.
    static func resetSettings(from current: AppSettings) -> AppSettings {
        // Decide Pro first if it never was, or finishing onboarding again
        // would make a free user look like one of those people.
        let decided = GrandfatherEvaluator.evaluate(current)
        var settings = AppSettingsDefaults.defaultSettings()
        settings.isGrandfathered = decided.isGrandfathered
        settings.proStatusEvaluated = decided.proStatusEvaluated
        settings.analyticsEnabled = current.analyticsEnabled
        return settings
    }
}
