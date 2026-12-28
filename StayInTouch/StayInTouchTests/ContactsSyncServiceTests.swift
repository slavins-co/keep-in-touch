//
//  ContactsSyncServiceTests.swift
//  KeepInTouchTests
//
//  Safety of the background Contacts sync (#397): a failed or empty fetch must
//  never mark tracked people as unavailable, and duplicate identifiers must
//  not trap.
//

import CoreData
import XCTest
@testable import StayInTouch

final class ContactsSyncServiceTests: XCTestCase {
    private struct FetchFailure: Error {}

    private var stack: CoreDataTestStack!
    private var context: NSManagedObjectContext!
    private var repo: CoreDataPersonRepository!

    override func setUp() {
        super.setUp()
        stack = CoreDataTestStack()
        context = stack.container.newBackgroundContext()
        repo = CoreDataPersonRepository(context: context)
    }

    func testThrowingFetchLeavesUnavailableFlagsUnchanged() async throws {
        try repo.save(makePerson(name: "Sample One", cnIdentifier: "cn-1", unavailable: false))
        try repo.save(makePerson(name: "Sample Two", cnIdentifier: "cn-2", unavailable: true))

        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: { throw FetchFailure() },
            context: context
        )

        XCTAssertEqual(flags(), ["Sample One": false, "Sample Two": true])
    }

    func testEmptyFetchWithTrackedPeopleSkipsDiff() async throws {
        try repo.save(makePerson(name: "Sample One", cnIdentifier: "cn-1", unavailable: false))

        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: { [] },
            context: context
        )

        XCTAssertEqual(flags(), ["Sample One": false])
    }

    func testDuplicateIdentifiersDoNotTrapAndFirstWins() async throws {
        try repo.save(makePerson(name: "Old Name", cnIdentifier: "cn-1", unavailable: true))

        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: {
                [
                    ContactSummary(identifier: "cn-1", displayName: "First Entry", initials: "FE"),
                    ContactSummary(identifier: "cn-1", displayName: "Second Entry", initials: "SE")
                ]
            },
            context: context
        )

        XCTAssertEqual(flags(), ["First Entry": false])
    }

    func testSuccessfulFetchStillMarksMissingContactUnavailable() async throws {
        try repo.save(makePerson(name: "Present", cnIdentifier: "cn-1", unavailable: false))
        try repo.save(makePerson(name: "Gone", cnIdentifier: "cn-2", unavailable: false))

        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: { [ContactSummary(identifier: "cn-1", displayName: "Present", initials: "PR")] },
            context: context
        )

        XCTAssertEqual(flags(), ["Present": false, "Gone": true])
    }

    /// Someone restored as "No name" and linked to their own card, which holds
    /// only a phone number, must not turn blank (#574).
    func testCardWithoutAName_keepsTheNameInTheApp() async throws {
        try repo.save(makePerson(name: "No name", cnIdentifier: "cn-1", unavailable: true))

        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: { [ContactSummary(identifier: "cn-1", displayName: "", initials: "")] },
            context: context
        )

        XCTAssertEqual(flags(), ["No name": false])
    }

    /// "Erase all data" waits for a sync, so it must report itself (#536).
    @MainActor
    func testSyncReportsItselfWhileItRuns() async throws {
        let seen = Recorder()
        await ContactsSyncService.syncExistingContacts(
            isAuthorized: true,
            fetch: {
                DispatchQueue.main.sync {
                    MainActor.assumeIsolated { seen.wasBusy = StoreWriteActivity.shared.isBusy }
                }
                return []
            },
            context: context
        )

        XCTAssertTrue(seen.wasBusy)
        XCTAssertFalse(StoreWriteActivity.shared.isBusy)
    }

    // MARK: - Helpers

    @MainActor
    private final class Recorder { var wasBusy = false }

    private func flags() -> [String: Bool] {
        // Locals, and the value-returning overload, keep the closure free of
        // `self` and of a mutated capture (Swift 6 Sendable checking).
        let context: NSManagedObjectContext = context
        let repo: CoreDataPersonRepository = repo
        return context.performAndWait {
            context.refreshAllObjects()
            var result: [String: Bool] = [:]
            for person in repo.fetchTracked(includePaused: true) {
                result[person.displayName] = person.contactUnavailable
            }
            return result
        }
    }

    private func makePerson(name: String, cnIdentifier: String, unavailable: Bool) -> Person {
        Person(
            identity: Person.Identity(id: UUID(), cnIdentifier: cnIdentifier, displayName: name, initials: String(name.prefix(2)), avatarColor: "#FF6B6B"),
            cadenceId: UUID(),
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(cadenceAddedAt: Date()),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: unavailable, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }
}
