//
//  EraseAllDataUseCase.swift
//  KeepInTouch
//
//  "Erase all data" in Settings (#536). The full list of what the app stores,
//  and what is kept and why, is in tasks/plans/2026-12-23-536-spec.md. A new
//  place to store user data must be added here.
//
//  Never touches Apple Contacts, the Pro purchase or its App Group cache.
//

import Foundation
import UserNotifications

@MainActor
struct EraseAllDataUseCase {
    var waitForWrites: () async -> Void
    var eraseStore: () throws -> Void
    var notificationCenter: UserNotificationCenterProtocol
    var rescheduler: NotificationRescheduling
    var defaults: UserDefaults
    var sharedDefaults: UserDefaults
    var birthdayCacheURL: URL?
    var temporaryDirectory: URL
    /// The database from before the App Group move, if its cleanup failed.
    var legacyStoreURL: URL?
    var clearMemory: () -> Void
    /// Widgets, and the names Siri and Shortcuts suggest.
    var refreshSystem: () -> Void
    var resetNavigation: () -> Void

    /// Throws, having changed nothing, when the store can't be emptied.
    func execute() async throws {
        // Nothing may suspend between these two, or a new write could start.
        await waitForWrites()
        try eraseStore()

        clearMemory()
        clearDefaults()
        clearFiles()
        refreshSystem()
        // Before the first await, so no screen draws the old people again.
        NotificationCenter.default.post(name: .dataDidErase, object: nil)

        // Waits for a run already in progress, which may have read people
        // before the erase, then clears the queue and the badge.
        await rescheduler.rescheduleAll()
        // Once the queue is empty, or a reminder that fires in between would
        // stay in Notification Center with a name on it.
        notificationCenter.removeAllDeliveredNotifications()
        // After the old screens are gone, or Home would open on the way out.
        resetNavigation()
    }

    private func clearDefaults() {
        RecentGroupsStore(defaults: defaults).clear()
        FreshStartPromptStore(defaults: defaults).clear()
        TipsDatastore.bumpEpoch(in: defaults)
        sharedDefaults.removeObject(forKey: AvatarStyleStore.key)
        sharedDefaults.removeObject(forKey: NicknameDisplayStore.key)
    }

    private func clearFiles() {
        var urls = [birthdayCacheURL].compactMap { $0 }
        // Export files wait here for the share sheet to finish.
        urls += (try? FileManager.default.contentsOfDirectory(
            at: temporaryDirectory, includingPropertiesForKeys: nil
        )) ?? []
        if let legacyStoreURL {
            urls += CoreDataStoreMigrator.sqliteSidecarSuffixes.map { URL(fileURLWithPath: legacyStoreURL.path + $0) }
        }
        for url in urls where FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                AppLogger.logError(error, category: AppLogger.general, context: "EraseAllDataUseCase.clearFiles")
            }
        }
    }
}

extension EraseAllDataUseCase {
    static func live(stack: CoreDataStack = .shared) -> EraseAllDataUseCase {
        EraseAllDataUseCase(
            waitForWrites: { await StoreWriteActivity.shared.waitUntilIdle() },
            eraseStore: { try StoreEraser(context: stack.viewContext).eraseAll() },
            notificationCenter: UNUserNotificationCenter.current(),
            rescheduler: NotificationScheduler.shared,
            defaults: .standard,
            sharedDefaults: AvatarStyleStore.sharedDefaults,
            birthdayCacheURL: BirthdayCache.fileURL,
            temporaryDirectory: FileManager.default.temporaryDirectory,
            legacyStoreURL: stack.leftoverLegacyStoreURL,
            clearMemory: {
                ToastCenter.shared.reset()
                ContactPhotoCache.clear()
                DeepLinkRouter.shared.pending = nil
            },
            refreshSystem: {
                WidgetRefresher.reloadAllTimelines()
                KeepInTouchShortcuts.peopleDidChange()
            },
            resetNavigation: { DeepLinkRouter.shared.selectedTab = 0 }
        )
    }
}
