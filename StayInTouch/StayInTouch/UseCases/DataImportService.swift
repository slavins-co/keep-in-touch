//
//  DataImportService.swift
//  KeepInTouch
//
//  Handles JSON import parsing, execution, and post-import contact matching.
//

import Foundation
import Contacts

struct DataImportService {
    let personRepository: PersonRepository
    let cadenceRepository: CadenceRepository
    let groupRepository: GroupRepository
    let touchEventRepository: TouchEventRepository
    /// Background persistence scope. Production callers wire the Core Data
    /// implementation from the composition root; tests inject a scheduler
    /// bound to an in-memory context so the import path can be exercised
    /// without touching the real store. UseCases never reference Core Data
    /// types directly — the scheduler protocol is the seam.
    let backgroundWorkScheduler: BackgroundWorkScheduler

    static func touchEventDedupKey(personId: UUID, date: Date, method: TouchMethod, notes: String?, calendar: Calendar) -> String {
        let dayKey = Int(calendar.startOfDay(for: date).timeIntervalSince1970)
        let notesKey = (notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(personId)-\(dayKey)-\(method.rawValue)-\(notesKey)"
    }

    /// The file's connections that the app doesn't have yet. One in the app
    /// stands for one in the file at most, so two of a kind on one day both
    /// come back (#566).
    static func newTouchEvents(
        in entries: [(personId: UUID, events: [ExportTouchEvent])],
        existing: (UUID) -> [TouchEvent],
        calendar: Calendar
    ) -> [(personId: UUID, event: ExportTouchEvent)] {
        typealias Keyed = (at: Date, key: String, edited: Bool)
        // The file drops fractions of a second.
        func sameMoment(_ a: Date, _ b: Date) -> Bool { abs(a.timeIntervalSince(b)) < 1 }
        // Surest first, so what's left over is what the app lacks.
        let rules: [(ExportTouchEvent, String, Keyed) -> Bool] = [
            { event, key, inApp in key == inApp.key && sameMoment(event.at, inApp.at) },
            // Edited here since the export. A note in the file is never dropped,
            // nor is a connection that only shares its moment with another.
            { event, _, inApp in inApp.edited && (event.notes ?? "").isEmpty && sameMoment(event.at, inApp.at) },
            { _, key, inApp in key == inApp.key }
        ]
        var known: [UUID: [Keyed]] = [:]
        var result: [(personId: UUID, event: ExportTouchEvent)] = []
        for (personId, events) in entries {
            func key(_ date: Date, _ method: TouchMethod, _ notes: String?) -> String {
                touchEventDedupKey(personId: personId, date: date, method: method, notes: notes, calendar: calendar)
            }
            let inApp = known[personId] ?? existing(personId).map {
                ($0.at, key($0.at, $0.method, $0.notes), $0.modifiedAt != $0.createdAt)
            }
            var unpaired = inApp
            var missing = events.map { event in
                (event: event, key: key(event.at, TouchMethod(rawValue: event.method) ?? .other, event.notes))
            }
            for matches in rules {
                missing = missing.filter { item in
                    guard let index = unpaired.firstIndex(where: { matches(item.event, item.key, $0) }) else { return true }
                    unpaired.remove(at: index)
                    return false
                }
            }
            result += missing.map { (personId, $0.event) }
            // Two entries in the file can go to one person.
            known[personId] = inApp + missing.map { ($0.event.at, $0.key, false) }
        }
        return result
    }

    func parseImportFile(url: URL) async -> ImportPreview? {
        guard url.startAccessingSecurityScopedResource() else { return nil }
        defer { url.stopAccessingSecurityScopedResource() }

        guard let data = try? Data(contentsOf: url) else { return nil }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // Try new format first, fall back to legacy [ExportPerson] array
        let importedPeople: [ExportPerson]
        let importedCadences: [ExportCadence]
        let importedGroups: [ExportGroup]

        if let exportData = try? decoder.decode(ExportData.self, from: data) {
            importedPeople = exportData.people.map(\.namedForImport)
            importedCadences = exportData.cadences
            importedGroups = exportData.groups
        } else if let legacyPeople = try? decoder.decode([ExportPerson].self, from: data) {
            importedPeople = legacyPeople.map(\.namedForImport)
            importedCadences = []
            importedGroups = []
        } else {
            return nil
        }

        // --- Cadence merge: match by normalized name, skip duplicates ---
        let existingCadences = cadenceRepository.fetchAll()
        let existingCadencesByName = Dictionary(
            grouping: existingCadences,
            by: { $0.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
        )
        var cadenceIdMap: [UUID: UUID] = [:]
        var newCadences: [ExportCadence] = []
        var updatedCadences: [ExportCadence] = []
        // A name the file repeats counts once: its first entry sets the values.
        var matchedCadenceIds: Set<UUID> = []

        for exportCadence in importedCadences {
            let normalized = exportCadence.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if let existing = existingCadencesByName[normalized]?.first {
                cadenceIdMap[exportCadence.id] = existing.id
                if matchedCadenceIds.insert(existing.id).inserted, exportCadence.applied(to: existing) != nil {
                    updatedCadences.append(exportCadence)
                }
            } else {
                let newId = UUID()
                cadenceIdMap[exportCadence.id] = newId
                newCadences.append(exportCadence)
            }
        }
        // Every starter frequency carries the default flag until someone chooses
        // one (I9), so a single flag is a choice. One made in this app stays:
        // choosing moves `modifiedAt`, an import or deleting the others doesn't.
        // One an import set on a frequency edited here also counts as chosen
        // here: a known limit, in the #547 spec.
        let fileDefaults = importedCadences.filter(\.isDefault)
        let appDefaults = existingCadences.filter(\.isDefault)
        let choseHere = appDefaults.count == 1 && appDefaults[0].modifiedAt != appDefaults[0].createdAt
        var chosenDefaultId = fileDefaults.count == 1 && fileDefaults[0].hasAllowedValues && !choseHere
            ? cadenceIdMap[fileDefaults[0].id] : nil
        // Already the only default: nothing to change or announce.
        if appDefaults.count == 1, appDefaults[0].id == chosenDefaultId { chosenDefaultId = nil }
        // Becoming the default is an update too, so the preview counts it.
        if let chosenDefaultId,
           !(newCadences + updatedCadences).contains(where: { cadenceIdMap[$0.id] == chosenDefaultId }),
           let entry = importedCadences.first(where: { cadenceIdMap[$0.id] == chosenDefaultId }) {
            updatedCadences.append(entry)
        }
        // Pass through any existing cadence IDs not in the export's cadence list
        for cadence in existingCadences {
            if cadenceIdMap[cadence.id] == nil {
                cadenceIdMap[cadence.id] = cadence.id
            }
        }

        // --- Group merge: same logic ---
        let existingGroups = groupRepository.fetchAll()
        let existingGroupsByName = Dictionary(
            grouping: existingGroups,
            by: { $0.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
        )
        var groupIdMap: [UUID: UUID] = [:]
        var newGroups: [ExportGroup] = []
        var updatedGroups: [ExportGroup] = []
        var matchedGroupIds: Set<UUID> = []

        for exportGroup in importedGroups {
            let normalized = exportGroup.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if let existing = existingGroupsByName[normalized]?.first {
                groupIdMap[exportGroup.id] = existing.id
                if matchedGroupIds.insert(existing.id).inserted, exportGroup.applied(to: existing) != nil {
                    updatedGroups.append(exportGroup)
                }
            } else {
                let newId = UUID()
                groupIdMap[exportGroup.id] = newId
                newGroups.append(exportGroup)
            }
        }
        for group in existingGroups {
            if groupIdMap[group.id] == nil {
                groupIdMap[group.id] = group.id
            }
        }

        // --- People classification ---
        // Never trust cnIdentifier from external files — use address book as trusted intermediary
        // Never a sample person: backups leave them out, and they go when the
        // sample data does, so nobody real may be merged into one (#573).
        let allExistingPeople = personRepository.fetchAll().filter { !$0.isDemoData }
        let existingById = Dictionary(uniqueKeysWithValues: allExistingPeople.map { ($0.id, $0) })

        // CN-based dedup: build lookup of tracked people by their CNContact identifier
        let existingByCNId: [String: Person] = Dictionary(
            allExistingPeople.compactMap { p in
                guard let cn = p.cnIdentifier else { return nil }
                return (cn, p)
            },
            uniquingKeysWith: { first, _ in first }
        )

        // Fetch device address book contacts: normalized name → [cnIdentifier]
        // Run on background thread to avoid blocking main thread for large contact lists
        let hasContactsAccess: Bool = {
            switch CNContactStore.authorizationStatus(for: .contacts) {
            case .authorized, .limited: return true
            default: return false
            }
        }()
        let deviceContactsByName: [String: [String]] = await Task.detached {
            guard hasContactsAccess else {
                return [:]
            }
            var result: [String: [String]] = [:]
            let store = CNContactStore()
            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey as CNKeyDescriptor,
                CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
                CNContactOrganizationNameKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            try? store.enumerateContacts(with: request) { contact, _ in
                let name = CNContactFormatter.string(from: contact, style: .fullName)
                    ?? contact.organizationName
                let normalized = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !normalized.isEmpty else { return }
                result[normalized, default: []].append(contact.identifier)
            }
            return result
        }.value

        // Name-only fallback for contacts not in address book
        let existingTrackedByName = Dictionary(
            grouping: allExistingPeople.filter { $0.isTracked },
            by: { Self.normalizedName($0.displayName) }
        )

        // Someone already here belongs to one entry in the file at most. People
        // the file knows by id come first, then people an earlier import
        // restored, so the rules below can't give either to a namesake (#567).
        let fileIds = Set(importedPeople.map(\.id))
        var takenIds = Set(allExistingPeople.map(\.id)).intersection(fileIds)
        let restoredIds = Self.matchRestored(
            importedPeople.filter { existingById[$0.id] == nil },
            to: allExistingPeople.filter { $0.isTracked && !takenIds.contains($0.id) },
            cadenceIdMap: cadenceIdMap, groupIdMap: groupIdMap,
            history: touchEventRepository.fetchAll(for:)
        )
        takenIds.formUnion(restoredIds.values)

        var newPeople: [ExportPerson] = []
        var updatedPeople: [ExportPerson] = []
        var remappedIds: [UUID: UUID] = [:]
        var ambiguousPeople: [(export: ExportPerson, candidates: [Person])] = []
        var skipped = 0
        var touchEventCount = 0

        for person in importedPeople {
            guard !person.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                skipped += 1
                continue
            }
            let normalizedName = Self.normalizedName(person.displayName)

            if existingById[person.id] != nil {
                // 1. UUID match — same app/DB
                updatedPeople.append(person)
            } else if let restoredId = restoredIds[person.id] {
                updatedPeople.append(person)
                remappedIds[person.id] = restoredId
            } else if person.hasStandInName {
                // The name says nothing about who this is (#574)
                newPeople.append(person)
            } else {
                // 2. CN match: find device contacts with this name, filter to tracked
                let cnIds = deviceContactsByName[normalizedName] ?? []
                let trackedMatches = cnIds.compactMap { existingByCNId[$0] }
                    .filter { existingById[$0.id] != nil }
                let uniqueMatches = Dictionary(grouping: trackedMatches, by: { $0.id })
                    .values.compactMap(\.first)

                let freeMatches = uniqueMatches.filter { !takenIds.contains($0.id) }

                if uniqueMatches.count == 1, let match = freeMatches.first {
                    // Single tracked match via address book → auto-match
                    updatedPeople.append(person)
                    remappedIds[person.id] = match.id
                    takenIds.insert(match.id)
                } else if freeMatches.count > 1 {
                    // Multiple tracked matches → user must disambiguate. One
                    // left over is no choice: rule 3 asks for shared history.
                    ambiguousPeople.append((export: person, candidates: freeMatches))
                } else if let namesakes = existingTrackedByName[normalizedName],
                          case let free = namesakes.filter({ !takenIds.contains($0.id) }),
                          free.count == 1, let match = free.first,
                          namesakes.count == 1
                            || Self.sharedEvents(person, touchEventRepository.fetchAll(for: match.id)) > 0 {
                    // 3. Name-only fallback (contact not in address book). With
                    // other namesakes here, only someone who has some of this
                    // history already, so it never lands on a stranger.
                    updatedPeople.append(person)
                    remappedIds[person.id] = match.id
                    takenIds.insert(match.id)
                } else {
                    // 4. No match → new contact
                    newPeople.append(person)
                }
            }
            touchEventCount += person.touchEvents?.count ?? 0
        }

        // The import uses the same rule, so the preview promises what it saves
        let newTouchEventCount = Self.newTouchEvents(
            in: (updatedPeople + ambiguousPeople.map(\.export) + newPeople).map {
                (remappedIds[$0.id] ?? $0.id, $0.touchEvents ?? [])
            },
            existing: touchEventRepository.fetchAll(for:),
            calendar: .current
        ).count

        return ImportPreview(
            newPeople: newPeople,
            updatedPeople: updatedPeople,
            skippedCount: skipped,
            touchEventCount: touchEventCount,
            newTouchEventCount: newTouchEventCount,
            newCadences: newCadences,
            newGroups: newGroups,
            cadenceIdMap: cadenceIdMap,
            groupIdMap: groupIdMap,
            remappedIds: remappedIds,
            ambiguousPeople: ambiguousPeople,
            updatedCadences: updatedCadences,
            updatedGroups: updatedGroups,
            chosenDefaultId: chosenDefaultId
        )
    }

    func executeImport(_ preview: ImportPreview) async -> ImportResult {
        await backgroundWorkScheduler.perform { scope -> ImportResult in
            let peopleRepo = scope.personRepository
            let touchRepo = scope.touchEventRepository
            let cadenceRepo = scope.cadenceRepository
            let groupRepo = scope.groupRepository

            let now = Date()
            var importedNewPeople: [(id: UUID, displayName: String)] = []
            // Only what was saved is counted, so nobody deletes a backup that
            // didn't come back (#575).
            var saveFailed = false
            var cadencesCreated = preview.newCadences.count
            var groupsCreated = preview.newGroups.count

            // 1. Create new cadences from import (batch save)
            let existingCadenceCount = cadenceRepo.fetchAll().count
            var cadencesToSave: [Cadence] = []
            for (index, exportCadence) in preview.newCadences.enumerated() {
                guard let newId = preview.cadenceIdMap[exportCadence.id] else { continue }
                cadencesToSave.append(Cadence(
                    id: newId,
                    name: exportCadence.name,
                    frequencyDays: exportCadence.frequencyDays,
                    warningDays: exportCadence.warningDays,
                    colorHex: exportCadence.colorHex,
                    isDefault: false,
                    sortOrder: existingCadenceCount + index,
                    createdAt: now,
                    modifiedAt: now
                ))
            }
            if !cadencesToSave.isEmpty {
                do {
                    try cadenceRepo.batchSave(cadencesToSave)
                } catch {
                    AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.executeImport.cadences")
                    saveFailed = true
                    cadencesCreated = 0
                }
            }

            // 2. Create new groups from import (batch save)
            let existingGroupCount = groupRepo.fetchAll().count
            var groupsToSave: [Group] = []
            for (index, exportGroup) in preview.newGroups.enumerated() {
                guard let newId = preview.groupIdMap[exportGroup.id] else { continue }
                groupsToSave.append(Group(
                    id: newId,
                    name: exportGroup.name,
                    colorHex: exportGroup.colorHex,
                    sortOrder: existingGroupCount + index,
                    createdAt: now,
                    modifiedAt: now
                ))
            }
            if !groupsToSave.isEmpty {
                do {
                    try groupRepo.batchSave(groupsToSave)
                } catch {
                    AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.executeImport.groups")
                    saveFailed = true
                    groupsCreated = 0
                }
            }

            // Give frequencies and groups nobody edited here the file's settings.
            let updated = Self.applyFileSettings(from: preview, cadences: cadenceRepo, groups: groupRepo)
            if updated.failed { saveFailed = true }
            cadencesCreated += updated.cadences
            groupsCreated += updated.groups

            // 3. Refresh valid cadence and group IDs after creation
            let allCadences = cadenceRepo.fetchAll()
            let defaultCadenceId = allCadences.first(where: { $0.isDefault })?.id ?? allCadences.first?.id ?? UUID()
            let validCadenceIds = Set(allCadences.map { $0.id })

            // Only match by internal UUID — never trust cnIdentifier from external files
            let existingById = Dictionary(uniqueKeysWithValues: peopleRepo.fetchAll().map { ($0.id, $0) })
            let existingCount = peopleRepo.fetchTracked(includePaused: true).count
            var sortOrder = existingCount
            let assignCadence = AssignCadenceUseCase(referenceDate: now)

            var personsToSave: [Person] = []
            var importedIdMap: [UUID: UUID] = [:]

            // 4. New people — remap cadenceId and groupIds
            for exportPerson in preview.newPeople {
                let newId = UUID()
                importedIdMap[exportPerson.id] = newId

                let fileCadenceId = exportPerson.cadenceId
                    .flatMap { preview.cadenceIdMap[$0] }
                    .flatMap { validCadenceIds.contains($0) ? $0 : nil }
                let mappedCadenceId = fileCadenceId ?? defaultCadenceId

                let mappedGroupIds = exportPerson.groupIds.compactMap { preview.groupIdMap[$0] ?? $0 }

                var person = Person(
                    identity: Person.Identity(
                        id: newId,
                        displayName: exportPerson.displayName,
                        nickname: exportPerson.nickname,
                        initials: InitialsBuilder.initials(for: exportPerson.displayName),
                        avatarColor: AvatarColors.randomHex()
                    ),
                    cadenceId: mappedCadenceId,
                    groupIds: mappedGroupIds,
                    isPaused: exportPerson.isPaused,
                    isTracked: true,
                    birthday: exportPerson.birthday.flatMap(Birthday.from(jsonString:)),
                    touchState: Person.TouchState(
                        lastTouchAt: exportPerson.lastTouchAt,
                        lastTouchMethod: exportPerson.lastTouch?.method,
                        lastTouchNotes: exportPerson.lastTouch?.notes,
                        nextTouchNotes: exportPerson.nextTouchNotes,
                        snoozedUntil: exportPerson.snoozedUntil,
                        customDueDate: exportPerson.customDueDate,
                        // The start of the file's frequency, so not for the default one.
                        cadenceAddedAt: fileCadenceId == nil ? nil : exportPerson.cadenceAddedAt
                    ),
                    notifications: Person.NotificationConfig(
                        notificationsMuted: exportPerson.notificationsMuted ?? false,
                        customBreachTime: exportPerson.breachTime,
                        birthdayNotificationsEnabled: exportPerson.birthdayNotificationsEnabled ?? true,
                        preferredMessenger: exportPerson.messenger
                    ),
                    metadata: Person.Metadata(
                        contactUnavailable: false,
                        isDemoData: false,
                        createdAt: exportPerson.createdAt,
                        modifiedAt: now,
                        sortOrder: sortOrder
                    )
                )
                person = assignCadence.assign(person: person, to: mappedCadenceId)
                personsToSave.append(person)
                importedNewPeople.append((id: newId, displayName: exportPerson.displayName))
                sortOrder += 1
            }

            // 5. Updated people — use remappedIds for CN/name-matched contacts
            // Include disambiguated people that the user resolved
            let allUpdatedPeople: [ExportPerson] = preview.updatedPeople + preview.ambiguousPeople
                .filter { preview.remappedIds[$0.export.id] != nil }
                .map(\.export)

            for exportPerson in allUpdatedPeople {
                let lookupId = preview.remappedIds[exportPerson.id] ?? exportPerson.id
                guard var person = existingById[lookupId] else { continue }
                importedIdMap[exportPerson.id] = person.id

                if !exportPerson.hasStandInName {
                    person.displayName = exportPerson.displayName
                    person.initials = InitialsBuilder.initials(for: exportPerson.displayName)
                }
                person.groupIds = exportPerson.groupIds.compactMap { preview.groupIdMap[$0] ?? $0 }
                person.isPaused = exportPerson.isPaused
                exportPerson.fillIn(&person)
                person.modifiedAt = now

                if let newCadenceId = exportPerson.cadenceId
                    .flatMap({ preview.cadenceIdMap[$0] }),
                   validCadenceIds.contains(newCadenceId) {
                    if newCadenceId != person.cadenceId {
                        person = assignCadence.assign(person: person, to: newCadenceId)
                    }
                    // Sets the due date of someone with nothing logged. The
                    // app's own date may be one onboarding made up (#546).
                    if let start = exportPerson.cadenceAddedAt { person.cadenceAddedAt = start }
                }
                personsToSave.append(person)
            }

            do {
                try peopleRepo.batchSave(personsToSave)
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.executeImport.people")
                // No history either: it would belong to nobody.
                return ImportResult(
                    importedPeople: [], totalPeople: 0,
                    cadencesCreated: cadencesCreated, groupsCreated: groupsCreated, saveFailed: true
                )
            }

            // 6. Touch events — fresh UUIDs, map personId to actual saved IDs
            let allExported = preview.newPeople + allUpdatedPeople
            // Track most recent event per person for denormalized field update
            var mostRecentEvent: [UUID: ExportTouchEvent] = [:]

            let newTouchEvents = DataImportService.newTouchEvents(
                in: allExported.compactMap { person in
                    importedIdMap[person.id].map { ($0, person.touchEvents ?? []) }
                },
                existing: touchRepo.fetchAll(for:),
                calendar: .current
            )

            var touchEventsToSave: [TouchEvent] = []
            for (actualPersonId, event) in newTouchEvents {
                touchEventsToSave.append(TouchEvent(
                    id: UUID(),
                    personId: actualPersonId,
                    at: event.at,
                    method: TouchMethod(rawValue: event.method) ?? .other,
                    notes: event.notes,
                    timeOfDay: event.timeOfDay.flatMap(TimeOfDay.init(rawValue:)),
                    createdAt: now,
                    modifiedAt: now
                ))

                // Track most recent event per person
                if let current = mostRecentEvent[actualPersonId] {
                    if event.at > current.at { mostRecentEvent[actualPersonId] = event }
                } else {
                    mostRecentEvent[actualPersonId] = event
                }
            }
            if !touchEventsToSave.isEmpty {
                do {
                    try touchRepo.batchSave(touchEventsToSave)
                } catch {
                    AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.executeImport.touchEvents")
                    saveFailed = true
                    mostRecentEvent = [:]
                }
            }

            // 7. Update denormalized fields from imported touch events
            if !mostRecentEvent.isEmpty {
                var denormUpdates: [Person] = []
                for (personId, recentEvent) in mostRecentEvent {
                    guard var person = peopleRepo.fetch(id: personId) else { continue }
                    // Only update if imported event is more recent than stored
                    if person.lastTouchAt == nil || recentEvent.at > (person.lastTouchAt ?? .distantPast) {
                        person.lastTouchAt = recentEvent.at
                        person.lastTouchMethod = TouchMethod(rawValue: recentEvent.method)
                        person.lastTouchNotes = recentEvent.notes
                        person.modifiedAt = now
                        denormUpdates.append(person)
                    }
                }
                if !denormUpdates.isEmpty {
                    do {
                        try peopleRepo.batchSave(denormUpdates)
                    } catch {
                        AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.executeImport.denorm")
                        saveFailed = true
                    }
                }
            }

            return ImportResult(
                importedPeople: importedNewPeople,
                totalPeople: preview.totalPeople,
                cadencesCreated: cadencesCreated,
                groupsCreated: groupsCreated,
                saveFailed: saveFailed
            )
        }
    }

    /// Starts from the stored rows, not the preview's, so nothing saved since
    /// the preview is lost. Returns how many of the preview's updates were
    /// saved, so a failed save isn't reported as imported.
    private static func applyFileSettings(
        from preview: ImportPreview, cadences: CadenceRepository, groups: GroupRepository
    ) -> (cadences: Int, groups: Int, failed: Bool) {
        let storedCadences = cadences.fetchAll()
        let defaultId = preview.chosenDefaultId.flatMap { id in storedCadences.first { $0.id == id }?.id }
        let changedCadences = storedCadences.compactMap { stored -> Cadence? in
            let file = preview.updatedCadences.first { preview.cadenceIdMap[$0.id] == stored.id }
            var updated = file?.applied(to: stored) ?? stored
            if let defaultId { updated.isDefault = stored.id == defaultId }
            return updated == stored ? nil : updated
        }
        let changedGroups = groups.fetchAll().compactMap { stored in
            preview.updatedGroups.first { preview.groupIdMap[$0.id] == stored.id }?.applied(to: stored)
        }
        var saved = (cadences: 0, groups: 0, failed: false)
        // Apart, so one failing doesn't stop the other.
        do {
            if !changedCadences.isEmpty { try cadences.batchSave(changedCadences) }
            saved.cadences = preview.updatedCadences.count
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.applyFileSettings.cadences")
            saved.failed = true
        }
        do {
            if !changedGroups.isEmpty { try groups.batchSave(changedGroups) }
            saved.groups = preview.updatedGroups.count
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "DataImportService.applyFileSettings.groups")
            saved.failed = true
        }
        return saved
    }

    // MARK: - Matching People

    private static func normalizedName(_ name: String) -> String {
        name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // The file drops fractions of a second.
    private static func second(_ date: Date) -> Int { Int(date.timeIntervalSince1970.rounded(.down)) }

    /// How many of the entry's connections the app has, as the import stored them.
    private static func sharedEvents(_ entry: ExportPerson, _ history: [TouchEvent]) -> Int {
        func mark(_ at: Date, _ method: TouchMethod, _ notes: String?) -> String {
            "\(second(at))-\(method.rawValue)-\(notes ?? "")"
        }
        let here = Set(history.map { mark($0.at, $0.method, $0.notes) })
        return (entry.touchEvents ?? [])
            .filter { here.contains(mark($0.at, TouchMethod(rawValue: $0.method) ?? .other, $0.notes)) }.count
    }

    /// People an earlier import restored: they got a new id, but kept the name
    /// and the creation date. Namesakes added together share both, so the best
    /// fit pairs first: the most history in common, then the most details the
    /// same, then the least of the file's history missing here. Someone with no
    /// history in common pairs only when the file has an entry for everyone
    /// here. Returns file id → app id.
    private static func matchRestored(
        _ entries: [ExportPerson], to people: [Person],
        cadenceIdMap: [UUID: UUID], groupIdMap: [UUID: UUID], history: (UUID) -> [TouchEvent]
    ) -> [UUID: UUID] {
        func key(_ name: String, _ createdAt: Date) -> String { "\(second(createdAt))-\(normalizedName(name))" }
        func sameDetails(_ entry: ExportPerson, _ person: Person) -> Int {
            [
                entry.cadenceId.flatMap { cadenceIdMap[$0] } == person.cadenceId,
                Set(entry.groupIds.map { groupIdMap[$0] ?? $0 }) == Set(person.groupIds),
                entry.birthday.flatMap(Birthday.from(jsonString:)) == person.birthday,
                entry.nickname == person.nickname
            ].filter { $0 }.count
        }

        let peopleByKey = Dictionary(grouping: people, by: { key($0.displayName, $0.createdAt) })
        var pairs: [(entry: UUID, person: UUID, fit: (Int, Int, Int))] = []
        for (key, namesakes) in Dictionary(grouping: entries, by: { key($0.displayName, $0.createdAt) }) {
            guard let candidates = peopleByKey[key] else { continue }
            for person in candidates {
                let events = history(person.id)
                for entry in namesakes {
                    let shared = sharedEvents(entry, events)
                    guard shared > 0 || candidates.count <= namesakes.count else { continue }
                    let missing = (entry.touchEvents?.count ?? 0) - shared
                    pairs.append((entry.id, person.id, (shared, sameDetails(entry, person), -missing)))
                }
            }
        }
        // Someone restored as "No name" and linked since goes by their card's
        // name now, so only the date and the history can find them (#574).
        for entry in entries where entry.hasStandInName {
            for person in people where person.displayName != entry.displayName
                && second(person.createdAt) == second(entry.createdAt) {
                let shared = sharedEvents(entry, history(person.id))
                guard shared > 0 else { continue }
                let missing = (entry.touchEvents?.count ?? 0) - shared
                pairs.append((entry.id, person.id, (shared, sameDetails(entry, person), -missing)))
            }
        }
        var result: [UUID: UUID] = [:]
        var taken: Set<UUID> = []
        for pair in pairs.sorted(by: { $0.fit > $1.fit })
        where result[pair.entry] == nil && !taken.contains(pair.person) {
            result[pair.entry] = pair.person
            taken.insert(pair.person)
        }
        return result
    }

    // MARK: - Post-Import Contact Matching

    func fetchContactMatches(people: [(id: UUID, displayName: String)]) async -> [ContactsFetcher.ContactMatchResult] {
        guard !people.isEmpty else { return [] }

        let status = CNContactStore.authorizationStatus(for: .contacts)
        switch status {
        case .authorized, .limited:
            break
        default:
            return []
        }

        // Sample people never own a card, so they don't compete for one (#573).
        let everyone = personRepository.fetchAll().filter { !$0.isDemoData }
        let imported = Set(people.map(\.id))
        let linkedCards = Set(everyone.compactMap(\.cnIdentifier))
        let unlinkedNames = Set(
            everyone.filter { $0.cnIdentifier == nil && !imported.contains($0.id) }.map { Self.normalizedName($0.displayName) }
        )
        // A card called "No name" isn't theirs: they are left to link by hand.
        let named = people.filter { $0.displayName != ExportPerson.standInName }
        let unnamed = people.filter { $0.displayName == ExportPerson.standInName }
            .map { ContactsFetcher.ContactMatchResult.noMatch(personId: $0.id, displayName: $0.displayName) }
        return await Task.detached { () -> [ContactsFetcher.ContactMatchResult] in
            do {
                return Self.withoutSharedCards(
                    try ContactsFetcher.matchByDisplayName(people: named),
                    linked: linkedCards, unlinkedNames: unlinkedNames
                ) + unnamed
            } catch {
                AppLogger.logError(error, category: AppLogger.contacts, context: "fetchContactMatches")
                return []
            }
        }.value
    }

    /// A Contacts card belongs to one person. When a namesake already has it or
    /// could be its owner, nobody gets it and the user links by hand.
    static func withoutSharedCards(
        _ results: [ContactsFetcher.ContactMatchResult], linked: Set<String>, unlinkedNames: Set<String>
    ) -> [ContactsFetcher.ContactMatchResult] {
        var uses: [String: Int] = [:]
        for case .matched(_, _, let card) in results { uses[card, default: 0] += 1 }
        return results.map { result in
            guard case .matched(let personId, let displayName, let card) = result,
                  linked.contains(card) || uses[card, default: 0] > 1
                    || unlinkedNames.contains(normalizedName(displayName)) else { return result }
            return .noMatch(personId: personId, displayName: displayName)
        }
    }
}
