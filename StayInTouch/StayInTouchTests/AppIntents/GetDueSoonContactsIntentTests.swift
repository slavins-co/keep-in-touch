//
//  GetDueSoonContactsIntentTests.swift
//  KeepInTouchTests
//
//  Intent return values are wrapped in opaque IntentResult containers
//  that can't be unwrapped from outside the App Intents framework, so
//  these tests verify the side effects (no throw, classification path
//  exercised) rather than the result payload.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class GetDueSoonContactsIntentTests: XCTestCase {
    private var harness: IntentTestHarness!

    override func tearDown() async throws {
        harness?.tearDown()
        harness = nil
        try await super.tearDown()
    }

    func testPerformDoesNotThrowWithEmptyState() async throws {
        harness = IntentTestHarness()
        _ = try await GetDueSoonContactsIntent().perform()
    }

    func testPerformDoesNotThrowWithPopulatedState() async throws {
        let cadenceId = UUID()
        let cadence = TestFactory.makeCadence(id: cadenceId, frequencyDays: 7)
        // Person whose effective due date is within `warningDays` of today.
        let person = TestFactory.makePerson(
            name: "Charlie",
            cadenceId: cadenceId,
            lastTouchAt: Calendar.current.date(byAdding: .day, value: -6, to: Date())
        )
        harness = IntentTestHarness(
            people: [person],
            cadences: [cadence]
        )
        _ = try await GetDueSoonContactsIntent().perform()
    }

    /// #438: the Due-Soon intent shares the Overdue intent's query path, so a
    /// custom due date two days out puts someone in Due Soon as it does on Home.
    func testDueSoonContactsHonorsCustomDueDateLikeHome() async throws {
        let context = CoreDataTestStack().container.viewContext
        let deps = AppDependencies(context: context)
        let now = Date()
        let cadenceId = UUID()
        let cadence = TestFactory.makeCadence(id: cadenceId, frequencyDays: 30)
        try deps.cadenceRepository.save(cadence)
        let person = TestFactory.makePerson(
            name: "CustomDueSoon",
            cadenceId: cadenceId,
            lastTouchAt: Calendar.current.date(byAdding: .day, value: -1, to: now),
            customDueDate: Calendar.current.date(byAdding: .day, value: 2, to: now)
        )
        try deps.personRepository.save(person)

        let home = PersonStatusService(referenceDate: now).dueSoonPeople([person], cadences: [cadence])
        XCTAssertEqual(home.map(\.displayName), ["CustomDueSoon"], "precondition: Home counts this person as due soon")

        let intent = await IntentActions(dependencies: deps).dueSoonContacts(referenceDate: now)
        XCTAssertEqual(intent.map(\.displayName), ["CustomDueSoon"])
    }
}
