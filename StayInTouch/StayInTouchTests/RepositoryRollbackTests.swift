//
//  RepositoryRollbackTests.swift
//  StayInTouchTests
//
//  A failed save must leave nothing pending in the context. Otherwise the
//  retry the log sheet asks for commits the failed insert as well (#369).
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class RepositoryRollbackTests: XCTestCase {
    private final class FailingContext: NSManagedObjectContext, @unchecked Sendable {
        var failsSave = false

        override func save() throws {
            if failsSave { throw CocoaError(.fileWriteOutOfSpace) }
            try super.save()
        }
    }

    private var stack: CoreDataTestStack!
    private var context: FailingContext!
    private var events: CoreDataTouchEventRepository!
    private let personId = UUID()

    override func setUp() async throws {
        try await super.setUp()
        stack = CoreDataTestStack()
        context = FailingContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = stack.container.persistentStoreCoordinator
        events = CoreDataTouchEventRepository(context: context)
    }

    private func makeEvent() -> TouchEvent {
        TestFactory.makeTouchEvent(personId: personId, method: .call)
    }

    func test_retryAfterFailedSave_writesOneEvent() throws {
        context.failsSave = true
        XCTAssertThrowsError(try events.save(makeEvent()))

        context.failsSave = false
        let retry = makeEvent()
        try events.save(retry)

        XCTAssertEqual(events.fetchAll(for: personId).map(\.id), [retry.id])
    }

    func test_retryAfterFailedBatchSave_writesOnlyTheRetry() throws {
        context.failsSave = true
        XCTAssertThrowsError(try events.batchSave([makeEvent(), makeEvent()]))

        context.failsSave = false
        let retry = makeEvent()
        try events.batchSave([retry])

        XCTAssertEqual(events.fetchAll(for: personId).map(\.id), [retry.id])
    }

    func test_failedDelete_isNotAppliedByALaterSave() throws {
        let kept = makeEvent()
        try events.save(kept)

        context.failsSave = true
        XCTAssertThrowsError(try events.delete(id: kept.id))
        XCTAssertThrowsError(try events.batchDelete(ids: [kept.id]))

        context.failsSave = false
        let other = makeEvent()
        try events.save(other)

        XCTAssertEqual(Set(events.fetchAll(for: personId).map(\.id)), [kept.id, other.id])
    }
}
