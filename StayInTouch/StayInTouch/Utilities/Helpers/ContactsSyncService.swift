//
//  ContactsSyncService.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import CoreData
import Foundation

enum ContactsSyncService {
    /// All parameters are test seams; the defaults are the production wiring.
    ///
    /// - Parameters:
    ///   - isAuthorized: whether Contacts access is already granted.
    ///   - fetch: reads all contacts; may throw.
    ///   - context: background context to sync into.
    static func syncExistingContacts(
        isAuthorized: Bool = ContactsFetcher.isAuthorized,
        fetch: @escaping @Sendable () throws -> [ContactSummary] = { try ContactsFetcher.fetchAll() },
        context: NSManagedObjectContext? = nil
    ) async {
        // A passive background sync must never trigger the Contacts permission
        // prompt. When access hasn't been granted yet (e.g. .notDetermined),
        // reading contacts would block on the system TCC dialog — which hangs
        // headless CI runners until the job times out (#342). Bail out cleanly;
        // onboarding owns the explicit access request. Still post the
        // notification so observers (e.g. HomeView) refresh as before.
        guard isAuthorized else {
            await MainActor.run {
                NotificationCenter.default.post(name: .contactsDidSync, object: nil)
            }
            return
        }

        // "Erase all data" waits for this, so a sync can't save people back (#536).
        await StoreWriteActivity.shared.begin()
        await sync(fetch: fetch, context: context)
        await StoreWriteActivity.shared.end()
    }

    private static func sync(
        fetch: @escaping @Sendable () throws -> [ContactSummary],
        context: NSManagedObjectContext?
    ) async {
        // A failed fetch yields nil, never [] - an empty list would make every
        // tracked person look deleted from Contacts (#397).
        let fetched: [ContactSummary]? = await Task.detached {
            do {
                return try fetch()
            } catch {
                AppLogger.logError(error, category: AppLogger.coreData, context: "ContactsSyncService.syncExistingContacts")
                return nil
            }
        }.value

        guard let summaries = fetched else {
            await MainActor.run {
                NotificationCenter.default.post(name: .contactsDidSync, object: nil)
            }
            return
        }

        // Duplicate identifiers must not trap; first entry wins.
        let byId = Dictionary(summaries.map { ($0.identifier, $0) }, uniquingKeysWith: { first, _ in first })
        let backgroundContext = context ?? CoreDataStack.shared.newBackgroundContext()

        // E4: collect all per-row updates and issue a single batchSave + one
        // widget refresh. Previously 100 contacts on refresh = 100 Core Data
        // transactions + 100 WidgetRefresher.reloadAllTimelines() calls. We
        // preserve the existing skip-if-already-marked behavior so the set
        // of rows that change is identical to the per-row version.
        let updates: [Person] = await backgroundContext.perform {
            let repo = CoreDataPersonRepository(context: backgroundContext)
            let people = repo.fetchTracked(includePaused: true)
            // An empty result while tracked people hold cnIdentifiers is
            // indistinguishable from a silent fetch failure; skip the diff.
            if byId.isEmpty, people.contains(where: { $0.cnIdentifier != nil }) {
                AppLogger.logWarning("Contacts fetch returned no contacts while tracked people are linked; skipping sync diff", category: AppLogger.contacts)
                return []
            }
            let now = Date()
            var changed: [Person] = []
            changed.reserveCapacity(people.count)

            for person in people {
                guard let cnId = person.cnIdentifier else { continue }
                var updated = person

                if let summary = byId[cnId] {
                    // Contact still exists — sync name, nickname and clear unavailable flag
                    // A card with only a phone number has no name to give (#574)
                    if summary.hasName {
                        updated.displayName = summary.displayName
                        updated.initials = summary.initials
                    }
                    updated.nickname = summary.nickname
                    if updated.contactUnavailable {
                        updated.contactUnavailable = false
                    }
                    // Sync birthday from CNContacts when not manually set
                    if updated.birthday == nil, let contactBirthday = summary.birthday {
                        updated.birthday = contactBirthday
                    }
                } else {
                    // Contact no longer found — mark unavailable
                    if !updated.contactUnavailable {
                        updated.contactUnavailable = true
                    } else {
                        continue // already marked, skip save
                    }
                }

                updated.modifiedAt = now
                changed.append(updated)
            }
            return changed
        }

        guard !updates.isEmpty else {
            await MainActor.run {
                NotificationCenter.default.post(name: .contactsDidSync, object: nil)
            }
            return
        }

        do {
            // batchUpsertEntities runs inside its own performAndWait on the
            // background context, executes a single context.save(), and fires
            // one WidgetRefresher.reloadAllTimelines() at the end.
            let repo = CoreDataPersonRepository(context: backgroundContext)
            try repo.batchSave(updates)
        } catch {
            AppLogger.logError(error, category: AppLogger.coreData, context: "ContactsSyncService.syncExistingContacts")
        }

        await MainActor.run {
            NotificationCenter.default.post(name: .contactsDidSync, object: nil)
        }
    }
}
