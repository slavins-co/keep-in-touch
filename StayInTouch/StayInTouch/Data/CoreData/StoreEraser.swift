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
        if let url = context.persistentStoreCoordinator?.persistentStores.first?.url,
           url.path != "/dev/null", !Self.compact(url) {
            AppLogger.logWarning("Could not fully compact the store after an erase", category: AppLogger.coreData)
        }
    }

    /// Deleted rows stay readable in the database file and its log until
    /// something overwrites them, and device backups copy both. Rewrites the
    /// file without them and empties the log. Best effort: false when it
    /// couldn't finish, for example while the widget reads. The rows are gone
    /// for the app either way.
    static func compact(_ url: URL) -> Bool {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return false }
        sqlite3_busy_timeout(database, 500)
        let rewritten = sqlite3_exec(database, "VACUUM", nil, nil, nil) == SQLITE_OK
        // The function, not the PRAGMA: a PRAGMA reports a blocked checkpoint
        // in its result row and still returns OK.
        let logEmptied = sqlite3_wal_checkpoint_v2(database, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil) == SQLITE_OK
        return rewritten && logEmptied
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
    /// here), and the answer about analytics, so it isn't asked again.
    static func resetSettings(from current: AppSettings) -> AppSettings {
        // Decide Pro first if it never was, or finishing onboarding again
        // would make a free user look like one of those people.
        let decided = GrandfatherEvaluator.evaluate(current)
        var settings = AppSettingsDefaults.defaultSettings()
        settings.isGrandfathered = decided.isGrandfathered
        settings.proStatusEvaluated = decided.proStatusEvaluated
        settings.analyticsEnabled = current.analyticsEnabled
        settings.analyticsAnswered = current.analyticsAnswered
        return settings
    }
}
