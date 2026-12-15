//
//  ContactImportService.swift
//  KeepInTouch
//
//  Handles importing contacts from the device's address book (CNContactStore).
//

import Contacts
import CoreData
import Foundation

struct ContactImportService {
    let personRepository: PersonRepository
    let touchEventRepository: TouchEventRepository
    let coreDataStack: CoreDataStack

    init(
        personRepository: PersonRepository,
        touchEventRepository: TouchEventRepository,
        coreDataStack: CoreDataStack = .shared
    ) {
        self.personRepository = personRepository
        self.touchEventRepository = touchEventRepository
        self.coreDataStack = coreDataStack
    }

    struct FetchResult {
        let contacts: [ContactSummary]
        let accessDenied: Bool
        let accessLimited: Bool
    }

    func fetchNewContacts() async -> FetchResult {
        let summaries = await Task.detached {
            do {
                return try ContactsFetcher.fetchAll()
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "ContactImportService.fetchNewContacts")
                return []
            }
        }.value

        if summaries.isEmpty {
            let status = CNContactStore.authorizationStatus(for: .contacts)
            let denied = (status == .denied || status == .restricted)
            let limited = Self.isLimitedAccess(status)
            return FetchResult(contacts: [], accessDenied: denied, accessLimited: limited)
        }

        let existing = Set(personRepository.fetchTracked(includePaused: true).compactMap { $0.cnIdentifier })
        let newContacts = summaries.filter { !existing.contains($0.identifier) }

        if newContacts.isEmpty {
            let status = CNContactStore.authorizationStatus(for: .contacts)
            let limited = Self.isLimitedAccess(status)
            return FetchResult(contacts: newContacts, accessDenied: false, accessLimited: limited)
        }

        return FetchResult(contacts: newContacts, accessDenied: false, accessLimited: false)
    }

    static func isLimitedAccess(_ status: CNAuthorizationStatus) -> Bool {
        if #available(iOS 18.0, *) {
            return status == .limited
        }
        return false
    }

    /// Returns `false` when nothing could be saved (no cadence to assign, or the
    /// save threw), so callers can avoid treating a failed import as done.
    @discardableResult
    func importSelectedContacts(_ summaries: [ContactSummary], groupAssignments: [String: UUID] = [:], lastTouchSelections: [String: LastTouchOption] = [:]) async -> Bool {
        guard !summaries.isEmpty else { return true }

        let backgroundContext = coreDataStack.newBackgroundContext()
        return await backgroundContext.perform {
            let peopleRepo = CoreDataPersonRepository(context: backgroundContext)
            let cadenceRepo = CoreDataCadenceRepository(context: backgroundContext)
            let touchRepo = CoreDataTouchEventRepository(context: backgroundContext)

            let cadences = cadenceRepo.fetchAll()
            let defaultCadenceId = cadences.first(where: { $0.isDefault })?.id ?? cadences.first?.id
            guard let defaultCadenceId else { return false }

            let existing = peopleRepo.fetchTracked(includePaused: true)
            var sortOrder = existing.count
            let now = Date()
            // Backstop: never create a second Person for a contact already imported.
            var knownIdentifiers = Set(existing.compactMap(\.cnIdentifier))

            var personsToSave: [Person] = []
            var touchEventsToSave: [TouchEvent] = []

            for summary in summaries {
                guard knownIdentifiers.insert(summary.identifier).inserted else { continue }
                let cadenceId = groupAssignments[summary.identifier] ?? defaultCadenceId
                let lastTouchOption = lastTouchSelections[summary.identifier] ?? .cantRemember
                let seedDate = lastTouchOption.approximateDate(from: now)

                let personId = UUID()
                let person = Person(
                    identity: Person.Identity(
                        id: personId,
                        cnIdentifier: summary.identifier,
                        displayName: summary.displayName,
                        nickname: summary.nickname,
                        initials: summary.initials,
                        avatarColor: AvatarColors.randomHex()
                    ),
                    cadenceId: cadenceId,
                    groupIds: [],
                    isPaused: false,
                    isTracked: true,
                    touchState: Person.TouchState(
                        lastTouchAt: seedDate,
                        lastTouchMethod: seedDate != nil ? .other : nil
                    ),
                    notifications: Person.NotificationConfig(
                        notificationsMuted: false,
                        birthdayNotificationsEnabled: true
                    ),
                    metadata: Person.Metadata(
                        contactUnavailable: false,
                        isDemoData: false,
                        createdAt: now,
                        modifiedAt: now,
                        sortOrder: sortOrder
                    )
                )

                personsToSave.append(AssignCadenceUseCase(referenceDate: now).assign(person: person, to: cadenceId))

                if let seedDate {
                    touchEventsToSave.append(TouchEvent(
                        id: UUID(),
                        personId: personId,
                        at: seedDate,
                        method: .other,
                        notes: nil,
                        timeOfDay: nil,
                        createdAt: now,
                        modifiedAt: now
                    ))
                }

                sortOrder += 1
            }

            // Each batchSave commits on its own, so the two saves are not atomic.
            // If people fail after their seed touches were saved, remove those
            // touches: a retry then starts clean instead of piling up orphans.
            var savedTouches = false
            do {
                if !touchEventsToSave.isEmpty {
                    try touchRepo.batchSave(touchEventsToSave)
                    savedTouches = true
                }
                try peopleRepo.batchSave(personsToSave)
                return true
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "ContactImportService.importSelectedContacts")
                backgroundContext.rollback()
                if savedTouches {
                    for touch in touchEventsToSave {
                        try? touchRepo.delete(id: touch.id)
                    }
                }
                return false
            }
        }
    }
}
