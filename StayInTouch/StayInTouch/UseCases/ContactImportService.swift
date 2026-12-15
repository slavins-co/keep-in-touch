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

    /// Cadence start for the `index`-th (0-based) of `count` people with no logged touch
    /// on a cadence of `frequencyDays`. Their first due date is
    /// `startOfDay(now) + 1 + floor(index * frequencyDays / count)` days, so due dates spread
    /// evenly from tomorrow across one period (4 people on 30 days: day 1, 8, 16, 23).
    /// Returned value is `dueDate - frequencyDays`, because due = cadenceAddedAt + frequency;
    /// it lies after `now - frequencyDays`, so nobody is overdue on day 0 (#395).
    static func staggeredCadenceStart(index: Int, count: Int, frequencyDays: Int, now: Date, calendar: Calendar = .current) -> Date {
        let safeCount = max(count, 1)
        let dueOffset = 1 + (index * frequencyDays) / safeCount
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: dueOffset - frequencyDays, to: today) ?? now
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

            let newSummaries = summaries.filter { knownIdentifiers.insert($0.identifier).inserted }
            let frequencyByCadence = Dictionary(uniqueKeysWithValues: cadences.map { ($0.id, $0.frequencyDays) })

            // #395: people with no seed date ("Can't remember") get first due dates
            // spread across one cadence period instead of all landing on the same day.
            // Count them per cadence, then hand out stagger slots in picker order.
            var unseededCountByCadence: [UUID: Int] = [:]
            for summary in newSummaries {
                let cadenceId = groupAssignments[summary.identifier] ?? defaultCadenceId
                let option = lastTouchSelections[summary.identifier] ?? .cantRemember
                if option.approximateDate(from: now) == nil {
                    unseededCountByCadence[cadenceId, default: 0] += 1
                }
            }
            var unseededIndexByCadence: [UUID: Int] = [:]

            for summary in newSummaries {
                let cadenceId = groupAssignments[summary.identifier] ?? defaultCadenceId
                let lastTouchOption = lastTouchSelections[summary.identifier] ?? .cantRemember
                let seedDate = lastTouchOption.approximateDate(from: now)

                var cadenceStart = now
                if seedDate == nil {
                    let index = unseededIndexByCadence[cadenceId, default: 0]
                    unseededIndexByCadence[cadenceId] = index + 1
                    cadenceStart = Self.staggeredCadenceStart(
                        index: index,
                        count: unseededCountByCadence[cadenceId] ?? 1,
                        frequencyDays: frequencyByCadence[cadenceId] ?? 30,
                        now: now
                    )
                }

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

                var assigned = AssignCadenceUseCase(referenceDate: cadenceStart).assign(person: person, to: cadenceId)
                assigned.modifiedAt = now
                personsToSave.append(assigned)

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
