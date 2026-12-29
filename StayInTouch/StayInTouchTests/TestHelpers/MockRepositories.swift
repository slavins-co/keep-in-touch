//
//  MockRepositories.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/24/26.
//

import Foundation
@testable import StayInTouch

// MARK: - MockPersonRepository

// @unchecked Sendable: single-threaded test double; mutable stub state is
// only touched from the test that owns it.
final class MockPersonRepository: PersonRepository, @unchecked Sendable {
    var people: [Person] = []
    var savedPersons: [Person] = []
    var deletedIds: [UUID] = []

    func fetch(id: UUID) -> Person? { people.first { $0.id == id } }
    func fetchAll() -> [Person] { people }
    func fetchTracked(includePaused: Bool) -> [Person] {
        people.filter { $0.isTracked && (includePaused || !$0.isPaused) }
    }
    func fetchByCadence(id: UUID, includePaused: Bool) -> [Person] {
        fetchTracked(includePaused: includePaused).filter { $0.cadenceId == id }
    }
    func fetchByGroup(id: UUID, includePaused: Bool) -> [Person] {
        fetchTracked(includePaused: includePaused).filter { $0.groupIds.contains(id) }
    }
    func searchByName(_ query: String, includePaused: Bool) -> [Person] {
        // Mirrors CoreDataPersonRepository: name or nickname (#521).
        fetchTracked(includePaused: includePaused).filter {
            $0.displayName.localizedCaseInsensitiveContains(query)
                || ($0.nickname?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    /// When set, `save` throws it (and records nothing).
    var saveError: Error?
    func save(_ person: Person) throws {
        if let saveError { throw saveError }
        savedPersons.append(person)
        if let idx = people.firstIndex(where: { $0.id == person.id }) {
            people[idx] = person
        } else {
            people.append(person)
        }
    }
    var batchSaveCallCount = 0
    /// When set, `batchSave` throws it (and saves nothing).
    var batchSaveError: Error?
    func batchSave(_ persons: [Person]) throws {
        batchSaveCallCount += 1
        if let batchSaveError { throw batchSaveError }
        for person in persons {
            try save(person)
        }
    }
    func delete(id: UUID) throws {
        deletedIds.append(id)
        people.removeAll { $0.id == id }
    }

    var pausedCountCallCount = 0
    func pausedCount() -> Int {
        pausedCountCallCount += 1
        return people.filter { $0.isTracked && $0.isPaused }.count
    }

    var snoozedCountCallCount = 0
    func snoozedCount(referenceDate: Date) -> Int {
        snoozedCountCallCount += 1
        return people.filter { $0.isTracked && ($0.snoozedUntil.map { $0 > referenceDate } ?? false) }.count
    }

    var trackedCountCallCount = 0
    func trackedCount() -> Int {
        trackedCountCallCount += 1
        return people.filter { $0.isTracked && !$0.isDemoData }.count
    }
}

// MARK: - MockCadenceRepository

final class MockCadenceRepository: CadenceRepository, @unchecked Sendable {
    var cadences: [Cadence] = []
    var fetchAllCallCount = 0

    func fetch(id: UUID) -> Cadence? { cadences.first { $0.id == id } }
    func fetchAll() -> [Cadence] {
        fetchAllCallCount += 1
        return cadences
    }
    func fetchDefaultCadences() -> [Cadence] { cadences.filter { $0.isDefault } }
    func save(_ cadence: Cadence) throws {
        if let idx = cadences.firstIndex(where: { $0.id == cadence.id }) {
            cadences[idx] = cadence
        } else {
            cadences.append(cadence)
        }
    }
    /// When set, `batchSave` throws it (and records nothing).
    var batchSaveError: Error?
    func batchSave(_ cadences: [Cadence]) throws {
        if let batchSaveError { throw batchSaveError }
        for cadence in cadences { try save(cadence) }
    }
    func delete(id: UUID) throws {
        cadences.removeAll { $0.id == id }
    }
}

// MARK: - MockGroupRepository

final class MockGroupRepository: GroupRepository, @unchecked Sendable {
    var groups: [Group] = []

    func fetch(id: UUID) -> Group? { groups.first { $0.id == id } }
    func fetchAll() -> [Group] { groups }
    func save(_ group: Group) throws {
        if let idx = groups.firstIndex(where: { $0.id == group.id }) {
            groups[idx] = group
        } else {
            groups.append(group)
        }
    }
    func batchSave(_ groups: [Group]) throws {
        for group in groups { try save(group) }
    }
    func delete(id: UUID) throws {
        groups.removeAll { $0.id == id }
    }

    var countCallCount = 0
    func count() -> Int {
        countCallCount += 1
        return groups.count
    }
}

// MARK: - MockTouchEventRepository

class MockTouchEventRepository: TouchEventRepository, @unchecked Sendable {
    var events: [TouchEvent] = []
    var savedEvents: [TouchEvent] = []
    var deletedIds: [UUID] = []
    var fetchAllForPersonCallCount = 0
    /// When set, `save` throws it (and records nothing).
    var saveError: Error?

    func fetch(id: UUID) -> TouchEvent? { events.first { $0.id == id } }
    func fetchAll(for personId: UUID) -> [TouchEvent] {
        fetchAllForPersonCallCount += 1
        return events.filter { $0.personId == personId }
    }
    func fetchAll(since: Date?) -> [TouchEvent] {
        let filtered = since.map { date in events.filter { $0.at >= date } } ?? events
        return filtered.sorted { $0.at > $1.at }
    }
    func fetchMostRecent(for personId: UUID) -> TouchEvent? {
        events.filter { $0.personId == personId }
            .sorted { $0.at > $1.at }
            .first
    }
    func save(_ touchEvent: TouchEvent) throws {
        if let saveError { throw saveError }
        savedEvents.append(touchEvent)
        if let idx = events.firstIndex(where: { $0.id == touchEvent.id }) {
            events[idx] = touchEvent
        } else {
            events.append(touchEvent)
        }
    }
    func batchSave(_ touchEvents: [TouchEvent]) throws {
        for event in touchEvents {
            try save(event)
        }
    }
    func delete(id: UUID) throws {
        deletedIds.append(id)
        events.removeAll { $0.id == id }
    }
    var batchDeleteCallCount = 0
    func batchDelete(ids: [UUID]) throws {
        batchDeleteCallCount += 1
        for id in ids {
            deletedIds.append(id)
        }
        events.removeAll { ids.contains($0.id) }
    }
}

// MARK: - MockSettingsRepository

final class MockSettingsRepository: AppSettingsRepository, @unchecked Sendable {
    var settings: AppSettings?
    var saveCount = 0
    var saveError: Error?

    func fetch() -> AppSettings? { settings }
    func save(_ settings: AppSettings) throws {
        if let saveError { throw saveError }
        self.settings = settings
        saveCount += 1
    }
}

// MARK: - TestFactory

enum TestFactory {
    static func makePerson(
        id: UUID = UUID(),
        name: String = "Test Person",
        cadenceId: UUID = UUID(),
        groupIds: [UUID] = [],
        lastTouchAt: Date? = nil,
        lastTouchMethod: TouchMethod? = nil,
        lastTouchNotes: String? = nil,
        isPaused: Bool = false,
        isTracked: Bool = true,
        snoozedUntil: Date? = nil,
        customDueDate: Date? = nil,
        birthday: Birthday? = nil,
        birthdayNotificationsEnabled: Bool = true,
        cnIdentifier: String? = nil,
        isDemoData: Bool = false
    ) -> Person {
        Person(
            identity: Person.Identity(
                id: id,
                cnIdentifier: cnIdentifier,
                displayName: name,
                initials: String(name.prefix(2)),
                avatarColor: "#FF6B6B"
            ),
            cadenceId: cadenceId,
            groupIds: groupIds,
            isPaused: isPaused,
            isTracked: isTracked,
            birthday: birthday,
            touchState: Person.TouchState(
                lastTouchAt: lastTouchAt,
                lastTouchMethod: lastTouchMethod,
                lastTouchNotes: lastTouchNotes,
                snoozedUntil: snoozedUntil,
                customDueDate: customDueDate,
                cadenceAddedAt: Date()
            ),
            notifications: Person.NotificationConfig(
                notificationsMuted: false,
                birthdayNotificationsEnabled: birthdayNotificationsEnabled
            ),
            metadata: Person.Metadata(
                contactUnavailable: false,
                isDemoData: isDemoData,
                createdAt: Date(),
                modifiedAt: Date(),
                sortOrder: 0
            )
        )
    }

    static func makeCadence(
        id: UUID = UUID(),
        name: String = "Weekly",
        frequencyDays: Int = 7,
        isDefault: Bool = true
    ) -> Cadence {
        Cadence(
            id: id,
            name: name,
            frequencyDays: frequencyDays,
            warningDays: 2,
            colorHex: nil,
            isDefault: isDefault,
            sortOrder: 0,
            createdAt: Date(),
            modifiedAt: Date()
        )
    }

    static func makeGroup(
        id: UUID = UUID(),
        name: String = "Work"
    ) -> Group {
        Group(
            id: id,
            name: name,
            colorHex: "#0A84FF",
            sortOrder: 0,
            createdAt: Date(),
            modifiedAt: Date()
        )
    }

    static func makeTouchEvent(
        id: UUID = UUID(),
        personId: UUID,
        at: Date = Date(),
        method: TouchMethod = .call,
        notes: String? = nil,
        timeOfDay: TimeOfDay? = nil
    ) -> TouchEvent {
        TouchEvent(
            id: id,
            personId: personId,
            at: at,
            method: method,
            notes: notes,
            timeOfDay: timeOfDay,
            createdAt: at,
            modifiedAt: at
        )
    }

    static func makeSettings(
        onboardingCompleted: Bool = false,
        demoModeEnabled: Bool = false,
        theme: Theme = .system,
        birthdayNotificationsEnabled: Bool = false,
        birthdayNotificationTime: LocalTime = LocalTime(hour: 9, minute: 0),
        birthdayIgnoreSnoozePause: Bool = true
    ) -> AppSettings {
        AppSettings(
            id: AppSettings.singletonId,
            theme: theme,
            notificationsEnabled: false,
            breachTimeOfDay: LocalTime(hour: 18, minute: 0),
            digestEnabled: false,
            digestDay: .friday,
            digestTime: LocalTime(hour: 18, minute: 0),
            notificationGrouping: .perType,
            badgeCountShowDueSoon: false,
            dueSoonWindowDays: 3,
            demoModeEnabled: demoModeEnabled,
            analyticsEnabled: true,
            hideContactNamesInNotifications: false,
            birthdayNotificationsEnabled: birthdayNotificationsEnabled,
            birthdayNotificationTime: birthdayNotificationTime,
            birthdayIgnoreSnoozePause: birthdayIgnoreSnoozePause,
            lastContactsSyncAt: nil,
            onboardingCompleted: onboardingCompleted,
            appVersion: ""
        )
    }
}
