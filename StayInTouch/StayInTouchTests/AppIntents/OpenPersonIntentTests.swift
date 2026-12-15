//
//  OpenPersonIntentTests.swift
//  KeepInTouchTests
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class OpenPersonIntentTests: XCTestCase {
    private var harness: IntentTestHarness!

    override func setUp() async throws {
        try await super.setUp()
        DeepLinkRouter.shared.pending = nil
    }

    override func tearDown() async throws {
        harness?.tearDown()
        harness = nil
        DeepLinkRouter.shared.pending = nil
        try await super.tearDown()
    }

    func testPerformSetsRouterPendingToPerson() async throws {
        let person = TestFactory.makePerson(name: "Mom")
        harness = IntentTestHarness(people: [person])

        let intent = OpenPersonIntent()
        intent.person = PersonAppEntity(person: person)
        _ = try await intent.perform()

        XCTAssertEqual(DeepLinkRouter.shared.pending, .person(person.id))
    }

    func testPerformWithStaleEntityThrowsPersonNotFound() async {
        harness = IntentTestHarness(people: [])

        let intent = OpenPersonIntent()
        intent.person = PersonAppEntity(
            id: UUID(),
            displayName: "Ghost",
            nickname: nil,
            lastTouchAt: nil
        )
        do {
            _ = try await intent.perform()
            XCTFail("Expected throw")
        } catch let error as IntentError {
            if case .personNotFound = error {
                // Pending must NOT be set to the stale id. The intent
                // surfaces a graceful error dialog instead of routing
                // anywhere — the user edits the shortcut to fix it.
                XCTAssertNotEqual(DeepLinkRouter.shared.pending, .person(intent.person.id))
            } else {
                XCTFail("Wrong IntentError: \(error)")
            }
        } catch {
            XCTFail("Wrong error: \(error)")
        }
    }
}
