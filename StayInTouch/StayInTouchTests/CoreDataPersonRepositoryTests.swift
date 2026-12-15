//
//  CoreDataPersonRepositoryTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/2/26.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class CoreDataPersonRepositoryTests: XCTestCase {
    private var context: NSManagedObjectContext!
    private var repo: CoreDataPersonRepository!

    override func setUp() async throws {
        try await super.setUp()
        let stack = CoreDataTestStack()
        context = stack.container.viewContext
        repo = CoreDataPersonRepository(context: context)
    }

    func testFetchTrackedExcludesPausedAndUntracked() throws {
        let cadenceId = UUID()
        let active = makePerson(name: "Active", cadenceId: cadenceId, isPaused: false, isTracked: true)
        let paused = makePerson(name: "Paused", cadenceId: cadenceId, isPaused: true, isTracked: true)
        let untracked = makePerson(name: "Untracked", cadenceId: cadenceId, isPaused: false, isTracked: false)

        try repo.save(active)
        try repo.save(paused)
        try repo.save(untracked)

        let tracked = repo.fetchTracked(includePaused: false)
        XCTAssertEqual(tracked.count, 1)
        XCTAssertEqual(tracked.first?.displayName, "Active")

        let trackedIncludingPaused = repo.fetchTracked(includePaused: true)
        XCTAssertEqual(trackedIncludingPaused.count, 2)
    }

    func testFetchByCadenceFiltersCorrectly() throws {
        let cadenceA = UUID()
        let cadenceB = UUID()
        let personA = makePerson(name: "A", cadenceId: cadenceA, isPaused: false, isTracked: true)
        let personB = makePerson(name: "B", cadenceId: cadenceB, isPaused: false, isTracked: true)

        try repo.save(personA)
        try repo.save(personB)

        let results = repo.fetchByCadence(id: cadenceA, includePaused: false)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayName, "A")
    }

    func testFetchByGroupFiltersCorrectly() throws {
        let cadenceId = UUID()
        let groupId = UUID()
        let grouped = makePerson(name: "Grouped", cadenceId: cadenceId, isPaused: false, isTracked: true, groupIds: [groupId])
        let ungrouped = makePerson(name: "Ungrouped", cadenceId: cadenceId, isPaused: false, isTracked: true)

        try repo.save(grouped)
        try repo.save(ungrouped)

        let results = repo.fetchByGroup(id: groupId, includePaused: false)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayName, "Grouped")
    }

    func testSearchByNameIsCaseInsensitive() throws {
        let cadenceId = UUID()
        let person = makePerson(name: "Sarah Chen", cadenceId: cadenceId, isPaused: false, isTracked: true)
        try repo.save(person)

        let results = repo.searchByName("sarah", includePaused: false)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayName, "Sarah Chen")
    }

    // MARK: - Edge Cases: Fetch

    func testFetchNonExistentIdReturnsNil() {
        XCTAssertNil(repo.fetch(id: UUID()))
    }

    func testFetchAllOnEmptyStoreReturnsEmpty() {
        XCTAssertTrue(repo.fetchAll().isEmpty)
    }

    func testFetchTrackedOnEmptyStoreReturnsEmpty() {
        XCTAssertTrue(repo.fetchTracked(includePaused: false).isEmpty)
        XCTAssertTrue(repo.fetchTracked(includePaused: true).isEmpty)
    }

    func testFetchByGroupWithNoPeopleReturnsEmpty() {
        XCTAssertTrue(repo.fetchByGroup(id: UUID(), includePaused: false).isEmpty)
    }

    func testSearchByNameNoMatchReturnsEmpty() throws {
        let person = makePerson(name: "Alice", cadenceId: UUID(), isPaused: false, isTracked: true)
        try repo.save(person)

        XCTAssertTrue(repo.searchByName("zzz", includePaused: false).isEmpty)
    }

    // MARK: - Edge Cases: Save / Delete

    func testSaveUpdatesExistingPerson() throws {
        let cadenceId = UUID()
        let person = makePerson(name: "Original", cadenceId: cadenceId, isPaused: false, isTracked: true)
        try repo.save(person)

        let updated = makePerson(id: person.id, name: "Updated", cadenceId: cadenceId, isPaused: false, isTracked: true)
        try repo.save(updated)

        let all = repo.fetchAll()
        XCTAssertEqual(all.count, 1, "Should upsert, not duplicate")
        XCTAssertEqual(all.first?.displayName, "Updated")
    }

    func testDeleteNonExistentIdDoesNotThrow() {
        XCTAssertNoThrow(try repo.delete(id: UUID()))
    }

    func testBatchSaveMultiplePersons() throws {
        let cadenceId = UUID()
        let people = [
            makePerson(name: "Alice", cadenceId: cadenceId, isPaused: false, isTracked: true),
            makePerson(name: "Bob", cadenceId: cadenceId, isPaused: false, isTracked: true),
            makePerson(name: "Carol", cadenceId: cadenceId, isPaused: false, isTracked: true)
        ]

        try repo.batchSave(people)

        XCTAssertEqual(repo.fetchAll().count, 3)
    }

    // MARK: - Overdue

    func testFetchOverdueReturnsPeoplePastSLA() throws {
        let cadenceId = UUID()
        let cadenceRepo = CoreDataCadenceRepository(context: context)
        let cadence = TestFactory.makeCadence(id: cadenceId, name: "Weekly", frequencyDays: 7)
        try cadenceRepo.save(cadence)

        let overduePerson = makePerson(
            name: "Overdue",
            cadenceId: cadenceId,
            isPaused: false,
            isTracked: true,
            lastTouchAt: Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        )
        try repo.save(overduePerson)

        let results = repo.fetchOverdue(referenceDate: Date())
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.displayName, "Overdue")
    }

    func testFetchOverdueExcludesPausedPeople() throws {
        let cadenceId = UUID()
        let cadenceRepo = CoreDataCadenceRepository(context: context)
        let cadence = TestFactory.makeCadence(id: cadenceId, name: "Weekly", frequencyDays: 7)
        try cadenceRepo.save(cadence)

        let pausedOverdue = makePerson(
            name: "PausedOverdue",
            cadenceId: cadenceId,
            isPaused: true,
            isTracked: true,
            lastTouchAt: Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        )
        try repo.save(pausedOverdue)

        let results = repo.fetchOverdue(referenceDate: Date())
        XCTAssertTrue(results.isEmpty)
    }

    /// I44: the Overdue intent calls `fetchOverdue`, which compares `lastTouchAt` to a cadence cutoff
    /// and never reads `customDueDate`. Home uses `PersonStatusService`, where a custom due date replaces the cadence.
    func testFetchOverdueHonorsCustomDueDateLikeHome() throws {
        let cadenceId = UUID()
        let cadence = TestFactory.makeCadence(id: cadenceId, name: "Monthly", frequencyDays: 30)
        try CoreDataCadenceRepository(context: context).save(cadence)

        let cal = Calendar.current
        let now = Date()
        var person = makePerson(
            name: "CustomDueYesterdayTouch",
            cadenceId: cadenceId,
            isPaused: false,
            isTracked: true,
            lastTouchAt: cal.date(byAdding: .day, value: -1, to: now)!
        )
        person.customDueDate = cal.date(byAdding: .day, value: -3, to: now)!
        try repo.save(person)

        // Home's source of truth: custom due date passed, so overdue.
        let homeOverdue = PersonStatusService(referenceDate: now).overduePeople([person], cadences: [cadence])
        XCTAssertEqual(homeOverdue.map(\.displayName), ["CustomDueYesterdayTouch"], "precondition: Home counts this person as overdue")

        let intentOverdue = repo.fetchOverdue(referenceDate: now)
        XCTAssertEqual(intentOverdue.map(\.displayName), ["CustomDueYesterdayTouch"], "fetchOverdue (Overdue intent) should agree with Home")
    }

    // MARK: - snoozedCount (#334)

    func testSnoozedCountCountsOnlyActiveSnoozes() throws {
        let now = Date()
        let future = Calendar.current.date(byAdding: .day, value: 3, to: now)!
        let past = Calendar.current.date(byAdding: .day, value: -3, to: now)!

        try repo.save(TestFactory.makePerson(name: "ActiveSnooze", isTracked: true, snoozedUntil: future))
        try repo.save(TestFactory.makePerson(name: "ExpiredSnooze", isTracked: true, snoozedUntil: past))
        try repo.save(TestFactory.makePerson(name: "NotSnoozed", isTracked: true, snoozedUntil: nil))

        XCTAssertEqual(repo.snoozedCount(referenceDate: now), 1)
    }

    func testSnoozedCountExcludesUntracked() throws {
        let now = Date()
        let future = Calendar.current.date(byAdding: .day, value: 3, to: now)!
        try repo.save(TestFactory.makePerson(name: "UntrackedSnoozed", isTracked: false, snoozedUntil: future))

        XCTAssertEqual(repo.snoozedCount(referenceDate: now), 0)
    }

    // MARK: - Helpers

    private func makePerson(
        id: UUID = UUID(),
        name: String,
        cadenceId: UUID,
        isPaused: Bool,
        isTracked: Bool,
        groupIds: [UUID] = [],
        lastTouchAt: Date? = nil
    ) -> Person {
        Person(
            identity: Person.Identity(id: id, displayName: name, initials: String(name.prefix(2)), avatarColor: "#FF6B6B"),
            cadenceId: cadenceId,
            groupIds: groupIds,
            isPaused: isPaused,
            isTracked: isTracked,
            touchState: Person.TouchState(lastTouchAt: lastTouchAt, cadenceAddedAt: Date()),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }
}
