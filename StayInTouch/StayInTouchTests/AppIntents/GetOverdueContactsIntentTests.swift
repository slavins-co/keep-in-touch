//
//  GetOverdueContactsIntentTests.swift
//  KeepInTouchTests
//
//  Intent return values are wrapped in opaque IntentResult containers
//  that can't be unwrapped from outside the App Intents framework, so
//  the classification is tested through `IntentActions.overdueContacts`,
//  the query the intent calls, against a real in-memory Core Data store.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class GetOverdueContactsIntentTests: XCTestCase {
    private var harness: IntentTestHarness!
    private var context: NSManagedObjectContext!
    private var deps: AppDependencies!
    private let now = Date()
    private let cadenceId = UUID()

    override func setUp() async throws {
        try await super.setUp()
        context = CoreDataTestStack().container.viewContext
        deps = AppDependencies(context: context)
    }

    override func tearDown() async throws {
        harness?.tearDown()
        harness = nil
        context = nil
        deps = nil
        try await super.tearDown()
    }

    // MARK: - perform

    func testPerformDoesNotThrowWithEmptyState() async throws {
        harness = IntentTestHarness()
        _ = try await GetOverdueContactsIntent().perform()
    }

    func testPerformDoesNotThrowWithPopulatedState() async throws {
        let cadence = TestFactory.makeCadence(id: cadenceId, frequencyDays: 7)
        let person = TestFactory.makePerson(name: "Alice", cadenceId: cadenceId, lastTouchAt: daysAgo(10))
        harness = IntentTestHarness(people: [person], cadences: [cadence])
        _ = try await GetOverdueContactsIntent().perform()
    }

    // MARK: - Query (agrees with Home)

    func testOverdueContactsReturnsPeoplePastCadence() async throws {
        try saveCadence(frequencyDays: 7)
        try save(TestFactory.makePerson(name: "Overdue", cadenceId: cadenceId, lastTouchAt: daysAgo(10)))
        try save(TestFactory.makePerson(name: "Recent", cadenceId: cadenceId, lastTouchAt: daysAgo(2)))

        let overdue = await IntentActions(dependencies: deps).overdueContacts(referenceDate: now)
        XCTAssertEqual(overdue.map(\.displayName), ["Overdue"])
    }

    func testOverdueContactsExcludesPausedSnoozedAndUntracked() async throws {
        try saveCadence(frequencyDays: 7)
        try save(TestFactory.makePerson(name: "Paused", cadenceId: cadenceId, lastTouchAt: daysAgo(10), isPaused: true))
        try save(TestFactory.makePerson(name: "Untracked", cadenceId: cadenceId, lastTouchAt: daysAgo(10), isTracked: false))
        try save(TestFactory.makePerson(name: "Snoozed", cadenceId: cadenceId, lastTouchAt: daysAgo(10), snoozedUntil: daysAgo(-3)))

        let overdue = await IntentActions(dependencies: deps).overdueContacts(referenceDate: now)
        XCTAssertTrue(overdue.isEmpty, "Got \(overdue.map(\.displayName))")
    }

    /// #438 (I44): a custom due date replaces the cadence on Home. The intent used a Core Data
    /// predicate on `lastTouchAt` that never read `customDueDate`, so it missed this person.
    func testOverdueContactsHonorsCustomDueDateLikeHome() async throws {
        let cadence = try saveCadence(frequencyDays: 30)
        let person = TestFactory.makePerson(
            name: "CustomDueYesterdayTouch",
            cadenceId: cadenceId,
            lastTouchAt: daysAgo(1),
            customDueDate: daysAgo(3)
        )
        try save(person)

        let homeOverdue = PersonStatusService(referenceDate: now).overduePeople([person], cadences: [cadence])
        XCTAssertEqual(homeOverdue.map(\.displayName), ["CustomDueYesterdayTouch"], "precondition: Home counts this person as overdue")

        let intentOverdue = await IntentActions(dependencies: deps).overdueContacts(referenceDate: now)
        XCTAssertEqual(intentOverdue.map(\.displayName), ["CustomDueYesterdayTouch"], "the Overdue intent should agree with Home")
    }

    /// The inverse: a future custom due date keeps someone off the list even when the cadence has lapsed.
    func testOverdueContactsHonorsFutureCustomDueDate() async throws {
        try saveCadence(frequencyDays: 7)
        try save(TestFactory.makePerson(name: "Rescheduled", cadenceId: cadenceId, lastTouchAt: daysAgo(30), customDueDate: daysAgo(-5)))

        let overdue = await IntentActions(dependencies: deps).overdueContacts(referenceDate: now)
        XCTAssertTrue(overdue.isEmpty, "Got \(overdue.map(\.displayName))")
    }

    func testOverdueContactsSortedLikeHome() async throws {
        let cadence = try saveCadence(frequencyDays: 7)
        let mild = TestFactory.makePerson(name: "Mild", cadenceId: cadenceId, lastTouchAt: daysAgo(9))
        let severe = TestFactory.makePerson(name: "Severe", cadenceId: cadenceId, lastTouchAt: daysAgo(40))
        try save(mild)
        try save(severe)

        let home = PersonStatusService(referenceDate: now).partition([mild, severe], cadences: [cadence]).overdue
        let intent = await IntentActions(dependencies: deps).overdueContacts(referenceDate: now)
        XCTAssertEqual(intent.map(\.displayName), home.map(\.displayName))
        XCTAssertEqual(intent.map(\.displayName), ["Severe", "Mild"])
    }

    // MARK: - Helpers

    @discardableResult
    private func saveCadence(frequencyDays: Int) throws -> Cadence {
        let cadence = TestFactory.makeCadence(id: cadenceId, name: "Cadence", frequencyDays: frequencyDays)
        try deps.cadenceRepository.save(cadence)
        return cadence
    }

    private func save(_ person: Person) throws {
        try deps.personRepository.save(person)
    }

    private func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: now)!
    }
}
