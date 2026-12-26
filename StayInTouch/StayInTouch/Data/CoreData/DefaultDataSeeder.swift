//
//  DefaultDataSeeder.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import CoreData

// @unchecked Sendable: context confined to performAndWait (see repository note).
final class DefaultDataSeeder: @unchecked Sendable {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    /// Runs at every launch. Starter groups are only for a new store, which has
    /// no settings row: anyone may delete all their groups, and those must not
    /// come back (#589). An erase keeps the row, so it asks for them. A store
    /// can't be left half seeded: everything goes in with one save.
    func seedIfNeeded(startingOver: Bool = false) throws {
        try context.performAndWait {
            let (cadenceCount, groupCount, settingsCount) = try seedCounts()
            if cadenceCount == 0 { seedDefaultCadences() }
            let needsGroups = groupCount == 0 && (settingsCount == 0 || startingOver)
            if needsGroups { seedDefaultGroups() }
            if settingsCount == 0 { seedAppSettings() }
            if cadenceCount == 0 || needsGroups || settingsCount == 0 {
                try context.save()
            }
        }
    }

    private func seedCounts() throws -> (Int, Int, Int) {
        let cadenceRequest: NSFetchRequest<GroupEntity> = GroupEntity.fetchRequest()
        cadenceRequest.fetchLimit = 1
        let cadenceCount = try context.count(for: cadenceRequest)

        let groupRequest: NSFetchRequest<TagEntity> = TagEntity.fetchRequest()
        groupRequest.fetchLimit = 1
        let groupCount = try context.count(for: groupRequest)

        let settingsRequest: NSFetchRequest<AppSettingsEntity> = AppSettingsEntity.fetchRequest()
        settingsRequest.fetchLimit = 1
        let settingsCount = try context.count(for: settingsRequest)

        return (cadenceCount, groupCount, settingsCount)
    }

    private func seedDefaultCadences() {
        let now = Date()
        let defaults: [(name: String, frequencyDays: Int, warningDays: Int, colorHex: String?)] = [
            ("Weekly", 7, 2, nil),
            ("Bi-Weekly", 14, 3, nil),
            ("Monthly", 30, 5, nil),
            ("Quarterly", 90, 10, nil)
        ]

        for (index, item) in defaults.enumerated() {
            let entity = GroupEntity(context: context)
            entity.id = UUID()
            entity.name = item.name
            entity.frequencyDays = Int64(item.frequencyDays)
            entity.warningDays = Int64(item.warningDays)
            entity.colorHex = item.colorHex
            entity.isDefault = true
            entity.sortOrder = Int64(index)
            entity.createdAt = now
            entity.modifiedAt = now
        }
    }

    private func seedDefaultGroups() {
        let now = Date()
        let defaults: [(name: String, colorHex: String)] = [
            ("Work", "#0A84FF"),
            ("Family", "#FF3B30"),
            ("Friend", "#34C759"),
            ("Mentor", "#FF9500")
        ]

        for (index, item) in defaults.enumerated() {
            let entity = TagEntity(context: context)
            entity.id = UUID()
            entity.name = item.name
            entity.colorHex = item.colorHex
            entity.sortOrder = Int64(index)
            entity.createdAt = now
            entity.modifiedAt = now
        }
    }

    private func seedAppSettings() {
        let entity = AppSettingsEntity(context: context)
        entity.id = AppSettings.singletonId
        entity.theme = Theme.system.rawValue
        entity.notificationsEnabled = false
        entity.breachTimeOfDay = LocalTime(hour: 18, minute: 0).toJsonString()
        entity.digestEnabled = false
        entity.digestDay = DayOfWeek.friday.rawValue
        entity.digestTime = LocalTime(hour: 18, minute: 0).toJsonString()
        entity.notificationGrouping = NotificationGrouping.perType.rawValue
        entity.dueSoonWindowDays = 3
        entity.demoModeEnabled = false
        entity.analyticsEnabled = true
        entity.lastContactsSyncAt = nil
        entity.onboardingCompleted = false
        entity.appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
