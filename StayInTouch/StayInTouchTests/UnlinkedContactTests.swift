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

    /// What the top of the person page says to VoiceOver, once the Contacts
    /// lookup is over.
    private func spokenLabels(_ detail: PersonDetailViewModel) async -> [String] {
        await detail.refreshContactInfo()
        let page = VStack {
            PersonHeroSection(
                viewModel: detail, onBirthdayEdit: {}, onResumePrompt: {}, onRemoveConfirm: {}, onLinkContact: {}
            )
            PersonQuickActionsBar(viewModel: detail, onQuickAction: { _ in }, onMessageWith: { _ in }, onFaceTime: {})
        }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UIHostingController(rootView: page)
        window.isHidden = false
        window.layoutIfNeeded()
        defer { window.isHidden = true }
        return labels(under: window)
    }

    private func labels(under object: NSObject) -> [String] {
        if object.isAccessibilityElement { return [object.accessibilityLabel ?? ""] }
        let children = (object.accessibilityElements as? [NSObject]) ?? (object as? UIView)?.subviews ?? []
        return children.flatMap { labels(under: $0) }
    }

    func testPersonWithoutALink_isOfferedOne() async throws {
        let restored = TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id)

        let labels = await spokenLabels(try makeDetail(restored))

        XCTAssertTrue(labels.contains("Call, unavailable"), "The page was read: \(labels)")
        XCTAssertTrue(labels.contains("Link to Contact"), "\(labels)")
        XCTAssertFalse(labels.contains("No phone number or email in Contacts."), "Nobody looked in Contacts: \(labels)")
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
