//
//  LogConnectionActionHandlerTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
private final class RecordingRescheduler: NotificationRescheduling {
    var callCount = 0
    /// Snapshot taken at the moment the reschedule runs, to prove ordering.
    var savedEventCountAtCall: Int?
    var savedPersonCountAtCall: Int?
    private let touchRepo: MockTouchEventRepository
    private let personRepo: MockPersonRepository

    init(touchRepo: MockTouchEventRepository, personRepo: MockPersonRepository) {
        self.touchRepo = touchRepo
        self.personRepo = personRepo
    }

    func rescheduleAll() async {
        callCount += 1
        savedEventCountAtCall = touchRepo.savedEvents.count
        savedPersonCountAtCall = personRepo.savedPersons.count
        // Yield so a handler that fires-and-forgets would return before this finishes.
        await Task.yield()
    }
}

@MainActor
final class LogConnectionActionHandlerTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var touchRepo: MockTouchEventRepository!
    private var rescheduler: RecordingRescheduler!
    private var sut: LogConnectionActionHandler!

    override func setUp() async throws {
        try await super.setUp()
        personRepo = MockPersonRepository()
        touchRepo = MockTouchEventRepository()
        rescheduler = RecordingRescheduler(touchRepo: touchRepo, personRepo: personRepo)
        sut = LogConnectionActionHandler(
            personRepository: personRepo,
            touchEventRepository: touchRepo,
            rescheduler: rescheduler
        )
    }

    func testLogReschedulesAfterSavingBeforeReturning() async {
        let person = TestFactory.makePerson(name: "Sample Person")
        personRepo.people = [person]

        await sut.handle(personId: person.id)

        XCTAssertEqual(rescheduler.callCount, 1)
        XCTAssertEqual(rescheduler.savedEventCountAtCall, 1, "touch must be saved before the reschedule runs")
        XCTAssertEqual(rescheduler.savedPersonCountAtCall, 1, "person must be saved before the reschedule runs")
    }

    func testLogSavesTouchWithOtherMethodAndNoNotes() async throws {
        let person = TestFactory.makePerson(name: "Sample Person", lastTouchNotes: "old note")
        personRepo.people = [person]

        await sut.handle(personId: person.id)

        let event = try XCTUnwrap(touchRepo.savedEvents.first)
        XCTAssertEqual(event.method, .other)
        XCTAssertNil(event.notes)
        let saved = try XCTUnwrap(personRepo.savedPersons.first)
        XCTAssertEqual(saved.lastTouchMethod, .other)
        XCTAssertNil(saved.lastTouchNotes)
        XCTAssertNil(saved.snoozedUntil)
    }

    func testLogClearsCustomDueDateSoTheReminderDoesNotComeBack() async throws {
        var person = TestFactory.makePerson(name: "Sample Person")
        person.customDueDate = Date(timeIntervalSinceNow: -86_400)
        personRepo.people = [person]

        await sut.handle(personId: person.id)

        let saved = try XCTUnwrap(personRepo.savedPersons.first)
        XCTAssertNil(saved.customDueDate)
    }

    func testUnknownPersonDoesNotRescheduleOrSave() async {
        await sut.handle(personId: UUID())

        XCTAssertEqual(rescheduler.callCount, 0)
        XCTAssertTrue(touchRepo.savedEvents.isEmpty)
    }
}
