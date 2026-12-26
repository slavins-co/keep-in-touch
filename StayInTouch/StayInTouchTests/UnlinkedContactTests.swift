//
//  UnlinkedContactTests.swift
//  KeepInTouchTests
//
//  People restored from a backup without a match in Contacts have no link.
//  Their page must offer one, or they can never be called, texted or emailed
//  from the app.
//

import SwiftUI
import UIKit
import XCTest
@testable import StayInTouch

@MainActor
final class UnlinkedContactTests: XCTestCase {

    private var stack: CoreDataStack!
    private var people: CoreDataPersonRepository!
    private var cadence: Cadence!

    override func setUp() async throws {
        try await super.setUp()
        stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        people = CoreDataPersonRepository(context: stack.viewContext)
        cadence = TestFactory.makeCadence()
        try CoreDataCadenceRepository(context: stack.viewContext).save(cadence)
    }

    override func tearDown() async throws {
        people = nil
        stack = nil
        try await super.tearDown()
    }

    private func makeDetail(_ person: Person) throws -> PersonDetailViewModel {
        try people.save(person)
        return PersonDetailViewModel(
            person: person,
            personRepository: people,
            cadenceRepository: CoreDataCadenceRepository(context: stack.viewContext),
            groupRepository: CoreDataGroupRepository(context: stack.viewContext),
            touchRepository: CoreDataTouchEventRepository(context: stack.viewContext)
        )
    }

    /// How tall the top of the person page is. Not read through the
    /// accessibility tree: that is empty on a fresh simulator, such as CI's.
    private func heroHeight(_ detail: PersonDetailViewModel) -> CGFloat {
        let hero = PersonHeroSection(
            viewModel: detail, onBirthdayEdit: {}, onResumePrompt: {}, onRemoveConfirm: {}, onLinkContact: {}
        )
        return UIHostingController(rootView: hero).sizeThatFits(in: CGSize(width: 354, height: 5_000)).height
    }

    func testPersonWithoutALink_isOfferedOne() async throws {
        let restored = try makeDetail(TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id))
        let linked = try makeDetail(
            TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id, cnIdentifier: "card")
        )
        await restored.refreshContactInfo()

        XCTAssertTrue(restored.needsContactLink)
        XCTAssertFalse(linked.needsContactLink)
        // The line and the button, a 44 pt target.
        XCTAssertGreaterThan(heroHeight(restored), heroHeight(linked) + 44)
    }

    // MARK: - One card, one person (#572)

    private func makeSettings() -> SettingsViewModel {
        let context = stack.viewContext
        return SettingsViewModel(
            coreDataStack: stack,
            settingsRepository: CoreDataAppSettingsRepository(context: context),
            cadenceRepository: CoreDataCadenceRepository(context: context),
            groupRepository: CoreDataGroupRepository(context: context),
            personRepository: people,
            touchEventRepository: CoreDataTouchEventRepository(context: context),
            notificationCenter: MockUserNotificationCenter()
        )
    }

    func testACardSomeoneHas_isNotLinkedAgain() throws {
        try people.save(TestFactory.makePerson(name: "Bob", cadenceId: cadence.id, cnIdentifier: "bob"))
        let work = TestFactory.makePerson(name: "Bob Work", cadenceId: cadence.id, cnIdentifier: "gone")
        let detail = try makeDetail(work)

        detail.relinkContact(cnIdentifier: "bob")

        XCTAssertEqual(people.fetch(id: work.id)?.cnIdentifier, "gone")
        XCTAssertEqual(detail.quickActionMessage, "Already linked to Bob.")
        XCTAssertEqual(
            makeSettings().linkContactManually(personId: work.id, cnIdentifier: "bob"), "Already linked to Bob."
        )
        XCTAssertEqual(people.fetch(id: work.id)?.cnIdentifier, "gone")
    }

    func testLinkingAfterAnImport_reportsWhetherItSaved() throws {
        let restored = TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id)
        try people.save(restored)
        let settings = makeSettings()

        XCTAssertNil(settings.linkContactManually(personId: restored.id, cnIdentifier: "card"))
        XCTAssertEqual(people.fetch(id: restored.id)?.cnIdentifier, "card")
        XCTAssertNotNil(settings.linkContactManually(personId: UUID(), cnIdentifier: "other"))
    }

    func testSamplePeople_areNotOfferedALink() throws {
        let sample = TestFactory.makePerson(name: "Sample", cadenceId: cadence.id, isDemoData: true)
        XCTAssertFalse(try makeDetail(sample).needsContactLink)
    }
}
