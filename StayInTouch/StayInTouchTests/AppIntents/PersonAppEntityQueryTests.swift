//
//  PersonAppEntityQueryTests.swift
//  KeepInTouchTests
//

import AppIntents
import XCTest
@testable import StayInTouch

@MainActor
final class PersonAppEntityQueryTests: XCTestCase {
    private var harness: IntentTestHarness!

    override func tearDown() async throws {
        harness?.tearDown()
        harness = nil
        try await super.tearDown()
    }

    func testEntitiesForIDsReturnsMatchingPeople() async throws {
        let alice = TestFactory.makePerson(name: "Alice")
        let bob = TestFactory.makePerson(name: "Bob")
        harness = IntentTestHarness(people: [alice, bob])

        let results = try await PersonAppEntityQuery().entities(for: [alice.id, bob.id])
        XCTAssertEqual(Set(results.map(\.id)), Set([alice.id, bob.id]))
    }

    func testEntitiesForIDsReturnsTombstoneForUnknownIDs() async throws {
        let alice = TestFactory.makePerson(name: "Alice")
        harness = IntentTestHarness(people: [alice])

        let unknown = UUID()
        let results = try await PersonAppEntityQuery().entities(for: [alice.id, unknown])
        // Tombstoning unknowns lets `perform()` run + throw a graceful
        // error instead of the framework's contextless re-prompt picker.
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results.first { $0.id == alice.id }?.displayName, "Alice")
        XCTAssertEqual(results.first { $0.id == unknown }?.displayName, PersonAppEntityQuery.staleDisplayName)
    }

    func testEntitiesMatchingFiltersByDisplayName() async throws {
        let mom = TestFactory.makePerson(name: "Mom")
        let other = TestFactory.makePerson(name: "Boss")
        harness = IntentTestHarness(people: [mom, other])

        let results = try await PersonAppEntityQuery().entities(matching: "mom")
        XCTAssertEqual(results.map(\.displayName), ["Mom"])
    }

    func testEntitiesMatchingIsCaseInsensitive() async throws {
        let alice = TestFactory.makePerson(name: "Alice")
        harness = IntentTestHarness(people: [alice])

        let results = try await PersonAppEntityQuery().entities(matching: "ALICE")
        XCTAssertEqual(results.count, 1)
    }

    func testEntitiesMatchingEmptyStringReturnsNothing() async throws {
        let alice = TestFactory.makePerson(name: "Alice")
        harness = IntentTestHarness(people: [alice])

        let results = try await PersonAppEntityQuery().entities(matching: "   ")
        XCTAssertEqual(results.count, 0)
    }

    func testSuggestedEntitiesSortsByLastTouchDescending() async throws {
        let now = Date()
        let recent = TestFactory.makePerson(
            name: "Recent",
            lastTouchAt: now.addingTimeInterval(-3600)
        )
        let stale = TestFactory.makePerson(
            name: "Stale",
            lastTouchAt: now.addingTimeInterval(-86_400 * 10)
        )
        let never = TestFactory.makePerson(name: "Never")
        harness = IntentTestHarness(people: [stale, recent, never])

        let results = try await PersonAppEntityQuery().suggestedEntities()
        XCTAssertEqual(results.map(\.displayName), ["Recent", "Stale", "Never"])
    }

    /// Siri only knows the names this returns.
    func testSuggestedEntities_coverEveryoneNotJustTheMostRecent() async throws {
        let people = (1...40).map { TestFactory.makePerson(name: "Person \($0)") }
        harness = IntentTestHarness(people: people)

        let results = try await PersonAppEntityQuery().suggestedEntities()
        XCTAssertEqual(Set(results.map(\.id)), Set(people.map(\.id)))
    }


    /// iOS keeps what it is handed for Siri, so a time in it would go stale.
    func testSuggestedEntities_giveNamesOnly() async throws {
        let mom = TestFactory.makePerson(name: "Mom", lastTouchAt: Date())
        var mike = TestFactory.makePerson(name: "Michael Smith", lastTouchAt: Date().addingTimeInterval(-60))
        mike.nickname = "Mike"
        harness = IntentTestHarness(people: [mom, mike])

        let suggested = try await PersonAppEntityQuery().suggestedEntities()
        let lookedUp = try await PersonAppEntityQuery().entities(for: [mom.id])

        XCTAssertNil(try XCTUnwrap(suggested.first).displayRepresentation.subtitle)
        XCTAssertNotNil(try XCTUnwrap(lookedUp.first).displayRepresentation.subtitle)
        // Two people called Mike need a second line, one that can't go stale.
        let second = try XCTUnwrap(suggested.last)
        XCTAssertEqual(second.displayRepresentation.subtitle.map { String(localized: $0) }, second.otherNames.first)
        XCTAssertEqual(second.otherNames.count, 1)
    }

    func testEntityShownNameFollowsSettingButDisplayNameStaysFull() {
        var mom = TestFactory.makePerson(name: "Margaret Slavin")
        mom.nickname = "Mom"
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: true).shownName, "Mom")
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: false).shownName, "Margaret Slavin")
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: true).displayName, "Margaret Slavin")
        // Siri hears either name, whichever is shown.
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: true).otherNames, ["Margaret Slavin"])
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: false).otherNames, ["Mom"])
        XCTAssertEqual(PersonAppEntity(person: mom, showsNicknames: true).displayRepresentation.synonyms.count, 1)
        XCTAssertEqual(PersonAppEntity(person: TestFactory.makePerson(name: "Bob"), showsNicknames: true).otherNames, [])
    }
}
