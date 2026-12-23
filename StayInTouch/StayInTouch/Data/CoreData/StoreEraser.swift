//
//  StoreEraser.swift
//  KeepInTouch
//
//  Empties the store for "Erase all data" (#536). Deletes rows instead of the
//  database file: the widget keeps its own connection to that file, and one
//  save means either everything goes or nothing does.
//

import CoreData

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
