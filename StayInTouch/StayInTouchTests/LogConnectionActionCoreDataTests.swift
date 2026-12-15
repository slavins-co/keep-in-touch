//
//  LogConnectionActionCoreDataTests.swift
//  KeepInTouchTests
//
//  The notification "Log Connection" action on a real Core Data stack: the
//  reschedule must see the new touch, or it re-adds tomorrow's reminder.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class LogConnectionActionCoreDataTests: XCTestCase {

    private final class ReadingRescheduler: NotificationRescheduling {
        let repository: PersonRepository
        let personId: UUID
        var seenLastTouchAt: Date?

        init(repository: PersonRepository, personId: UUID) {
            self.repository = repository
            self.personId = personId
        }

        func rescheduleAll() async {
            seenLastTouchAt = repository.fetch(id: personId)?.lastTouchAt
        }
    }

    func testRescheduleReadsTheTouchJustLogged() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let repository = CoreDataPersonRepository(context: stack.viewContext)
        let longAgo = Date(timeIntervalSinceNow: -30 * 86_400)
        let person = TestFactory.makePerson(name: "Sample Person", lastTouchAt: longAgo)
        try repository.save(person)
        // Hold the object registered in the view context, as a visible list would.
        let request: NSFetchRequest<PersonEntity> = PersonEntity.fetchRequest()
        request.returnsObjectsAsFaults = false
        let registered = try stack.viewContext.fetch(request)
        XCTAssertEqual(registered.count, 1)
        let rescheduler = ReadingRescheduler(repository: repository, personId: person.id)

        await LogConnectionActionHandler.live(stack: stack, rescheduler: rescheduler)
            .handle(personId: person.id)

        let seen = try XCTUnwrap(rescheduler.seenLastTouchAt)
        XCTAssertGreaterThan(seen, longAgo.addingTimeInterval(86_400))
        withExtendedLifetime(registered) {}
    }
}
