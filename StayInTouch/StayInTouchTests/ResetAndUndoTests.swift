//
//  ResetAndUndoTests.swift
//  KeepInTouchTests
//
//  #576: a reset, a snooze and a reminder date have no history entry, so
//  taking a log back must not rebuild the person from history alone.
//

import XCTest
@testable import StayInTouch

@MainActor
final class ResetAndUndoTests: XCTestCase {
    private let people = MockPersonRepository()
    private let cadences = MockCadenceRepository()
    private let touches = MockTouchEventRepository()
    private let now = Date()
    private var monthly: Cadence!

    override func setUp() async throws {
        try await super.setUp()
        monthly = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        cadences.cadences = [monthly]
    }

    private func days(_ count: Int) -> Date { Calendar.current.date(byAdding: .day, value: count, to: now)! }

    /// Reset today, last real connection 60 days ago.
    private func resetPerson(_ name: String = "Reset", snoozedUntil: Date? = nil) -> Person {
        let person = TestFactory.makePerson(name: name, cadenceId: monthly.id, lastTouchAt: now, snoozedUntil: snoozedUntil)
        people.people.append(person)
        touches.events.append(TestFactory.makeTouchEvent(personId: person.id, at: days(-60)))
        return person
    }

    private func stored(_ person: Person) -> Person? { people.fetch(id: person.id) }

    private func detail(_ person: Person) -> PersonDetailViewModel {
        PersonDetailViewModel(
            person: person, personRepository: people, cadenceRepository: cadences,
            groupRepository: MockGroupRepository(), touchRepository: touches
        )
    }

    // MARK: - Undo and delete

    func testUndo_keepsAReset() throws {
        let person = resetPerson()
        let sut = detail(person)
        sut.undoTouch(try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date())))
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
        XCTAssertNil(stored(person)?.lastTouchMethod)
        XCTAssertEqual(touches.events.count, 1)
    }

    func testUndo_givesBackTheSnoozeAndReminderDate() throws {
        let person = TestFactory.makePerson(
            cadenceId: monthly.id, lastTouchAt: days(-60), snoozedUntil: days(20), customDueDate: days(25)
        )
        people.people = [person]
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        XCTAssertNil(stored(person)?.snoozedUntil)
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.snoozedUntil, days(20))
        XCTAssertEqual(stored(person)?.customDueDate, days(25))
        XCTAssertEqual(stored(person)?.lastTouchAt, days(-60))
    }

    func testUndo_keepsASnoozeChosenSince() throws {
        let person = TestFactory.makePerson(cadenceId: monthly.id, lastTouchAt: days(-60), snoozedUntil: days(20))
        people.people = [person]
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        sut.snooze(until: days(3))
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.snoozedUntil, days(3))
    }

    /// A shortcut can log while the Undo toast is up.
    func testUndo_keepsANewerConnection() throws {
        let person = resetPerson()
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        let newer = TestFactory.makeTouchEvent(personId: person.id, at: Date().addingTimeInterval(1), method: .text)
        touches.events.append(newer)
        people.people = [BulkLogTouchUseCase.applyTouch(to: try XCTUnwrap(stored(person)), event: newer, now: now)]
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.lastTouchAt, newer.at)
        XCTAssertEqual(stored(person)?.lastTouchMethod, .text)
    }

    func testDeletingAnOldEntry_keepsAReset() {
        let person = resetPerson()
        detail(person).deleteTouch(touches.events[0])
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
    }

    /// A reset keeps the newest entry's method, which goes with that entry.
    func testDeletingTheNewestEntryAfterAReset_dropsItsMethodAndNotes() throws {
        let old = TestFactory.makeTouchEvent(personId: UUID(), at: days(-60), method: .text, notes: "Lunch")
        let person = TestFactory.makePerson(
            id: old.personId, cadenceId: monthly.id, lastTouchAt: now, lastTouchMethod: .text, lastTouchNotes: "Lunch"
        )
        people.people = [person]
        touches.events = [old]
        detail(person).deleteTouch(old)
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
        XCTAssertNil(stored(person)?.lastTouchMethod)
        XCTAssertNil(stored(person)?.lastTouchNotes)
    }

    func testUndo_keepsABackDatedConnectionLoggedSince() throws {
        let person = TestFactory.makePerson(cadenceId: monthly.id, lastTouchAt: days(-60), snoozedUntil: days(20))
        people.people = [person]
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        XCTAssertTrue(sut.logTouch(method: .text, notes: nil, date: days(-1)))
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.lastTouchAt, days(-1))
        XCTAssertEqual(stored(person)?.lastTouchMethod, .text)
    }

    func testUndo_keepsAReset_afterABackDatedLog() throws {
        let person = resetPerson()
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        XCTAssertTrue(sut.logTouch(method: .text, notes: nil, date: days(-1)))
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
    }

    func testUndo_doesNotGoBackToADeletedEntry() throws {
        let person = TestFactory.makePerson(cadenceId: monthly.id, lastTouchAt: days(-3), snoozedUntil: days(20))
        let older = TestFactory.makeTouchEvent(personId: person.id, at: days(-60))
        let recent = TestFactory.makeTouchEvent(personId: person.id, at: days(-3))
        people.people = [person]
        touches.events = [older, recent]
        let sut = detail(person)
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        sut.deleteTouch(recent)
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.lastTouchAt, days(-60))
        XCTAssertEqual(stored(person)?.snoozedUntil, days(20))
    }

    /// The back-dated dinner is newer than the text, but the reset is newer
    /// than both, so the text's method and note were still on the person.
    func testDeletingTheEntryAResetKept_takesItsNoteAway() {
        let text = TestFactory.makeTouchEvent(personId: UUID(), at: days(-60), method: .text, notes: "Lunch")
        let person = TestFactory.makePerson(
            id: text.personId, cadenceId: monthly.id, lastTouchAt: now, lastTouchMethod: .text, lastTouchNotes: "Lunch"
        )
        people.people = [person]
        touches.events = [text]
        let sut = detail(person)
        sut.logTouch(method: .irl, notes: "Dinner", date: days(-10))
        XCTAssertEqual(stored(person)?.lastTouchNotes, "Lunch")
        sut.deleteTouch(text)
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
        XCTAssertEqual(stored(person)?.lastTouchMethod, .irl)
        XCTAssertEqual(stored(person)?.lastTouchNotes, "Dinner")
    }

    func testAFailedDelete_changesNothing() throws {
        final class Failing: MockTouchEventRepository, @unchecked Sendable {
            override func delete(id: UUID) throws { throw CocoaError(.fileWriteOutOfSpace) }
        }
        let failing = Failing()
        let person = resetPerson()
        let sut = PersonDetailViewModel(
            person: person, personRepository: people, cadenceRepository: cadences,
            groupRepository: MockGroupRepository(), touchRepository: failing
        )
        let logged = try XCTUnwrap(sut.saveNewTouch(method: .call, notes: nil, date: Date()))
        sut.undoTouch(logged)
        XCTAssertEqual(stored(person)?.lastTouchAt, logged.at)
    }

    // MARK: - "Forgot someone?"

    private func edit(_ first: [Person], to final: [Person], date: Date) throws {
        let sut = BulkLogTouchUseCase(personRepository: people, touchEventRepository: touches)
        let batch = try sut.execute(personIds: first.map(\.id), method: .irl, notes: nil, date: date)
        try sut.reconcile(
            priorEventIds: batch.writtenEvents.map(\.id), priorPersonIds: first.map(\.id),
            priorClocks: batch.clocksBefore, finalPersonIds: final.map(\.id), method: .irl, notes: nil, date: date
        )
    }

    func testRemovedFromAGroupLog_goesBackToHowTheyWere() throws {
        let removed = resetPerson(snoozedUntil: days(20)), kept = resetPerson("Kept")
        try edit([removed, kept], to: [kept], date: Date())
        XCTAssertEqual(stored(removed)?.lastTouchAt, now)
        XCTAssertEqual(stored(removed)?.snoozedUntil, days(20))
        XCTAssertEqual(stored(kept)?.lastTouchMethod, .irl)
    }

    func testAddedToAGroupLog_losesTheirSnoozeAndReminderDate() throws {
        let first = resetPerson()
        let added = TestFactory.makePerson(cadenceId: monthly.id, snoozedUntil: days(20), customDueDate: days(-1))
        people.people.append(added)
        try edit([first], to: [first, added], date: Date())
        XCTAssertNil(stored(added)?.snoozedUntil)
        XCTAssertNil(stored(added)?.customDueDate)
    }

    func testKeptInAGroupLog_keepsASnoozeChosenSince() throws {
        let person = resetPerson(snoozedUntil: days(20))
        let sut = BulkLogTouchUseCase(personRepository: people, touchEventRepository: touches)
        let date = Date()
        let batch = try sut.execute(personIds: [person.id], method: .irl, notes: nil, date: date)
        detail(try XCTUnwrap(stored(person))).snooze(until: days(3))
        try sut.reconcile(
            priorEventIds: batch.writtenEvents.map(\.id), priorPersonIds: [person.id], priorClocks: batch.clocksBefore,
            finalPersonIds: [person.id], method: .irl, notes: nil, date: date
        )
        XCTAssertEqual(stored(person)?.snoozedUntil, days(3))
        XCTAssertEqual(stored(person)?.lastTouchAt, date)
    }

    func testAFailedEdit_canBeRetried() throws {
        let removed = resetPerson(), kept = resetPerson("Kept")
        let sut = BulkLogTouchUseCase(personRepository: people, touchEventRepository: touches)
        let date = Date()
        let batch = try sut.execute(personIds: [removed.id, kept.id], method: .irl, notes: nil, date: date)
        let edit = {
            try sut.reconcile(
                priorEventIds: batch.writtenEvents.map(\.id), priorPersonIds: [removed.id, kept.id],
                priorClocks: batch.clocksBefore, finalPersonIds: [kept.id], method: .irl, notes: nil, date: date
            )
        }
        people.batchSaveError = CocoaError(.fileWriteOutOfSpace)
        XCTAssertThrowsError(try edit())
        people.batchSaveError = nil
        _ = try edit()
        XCTAssertEqual(stored(removed)?.lastTouchAt, now)
        XCTAssertEqual(touches.fetchAll(for: removed.id).count, 1)
        XCTAssertEqual(touches.fetchAll(for: kept.id).count, 2)
    }

    func testBackDatedGroupLog_keepsAReset() throws {
        let person = resetPerson()
        try edit([person], to: [person], date: days(-10))
        XCTAssertEqual(stored(person)?.lastTouchAt, now)
        XCTAssertEqual(touches.events.count, 2)
    }

    // MARK: - Reset

    func testReset_clearsAPassedReminderDate_andKeepsALaterOne() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let repository = CoreDataPersonRepository(context: stack.viewContext)
        let dates = [-1: nil, 0: nil, 5: days(5)] as [Int: Date?]
        for (offset, kept) in dates {
            let person = TestFactory.makePerson(cadenceId: monthly.id, customDueDate: days(offset))
            try repository.batchSave([person])
            let home = HomeViewModel(
                personRepository: repository, cadenceRepository: cadences, groupRepository: MockGroupRepository(),
                settingsRepository: MockSettingsRepository(),
                promptStore: FreshStartPromptStore(defaults: try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString)))
            )
            _ = await home.executeFreshStart()
            XCTAssertEqual(repository.fetch(id: person.id)?.customDueDate, kept, "\(offset) days, Home")

            try repository.save(person)
            await SettingsViewModel(
                coreDataStack: stack, settingsRepository: MockSettingsRepository(), cadenceRepository: cadences,
                groupRepository: MockGroupRepository(), personRepository: repository, touchEventRepository: touches,
                notificationCenter: MockUserNotificationCenter()
            ).resetAllFrequencies()
            let fresh = CoreDataPersonRepository(context: stack.newBackgroundContext())
            XCTAssertEqual(fresh.fetch(id: person.id)?.customDueDate, kept, "\(offset) days, Settings")
        }
    }
}
