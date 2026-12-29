//
//  StalePersonWriteTests.swift
//  KeepInTouchTests
//
//  #538: a connection logged from a reminder, Siri or Shortcuts while a
//  screen holds an older copy of that person. The next edit on that screen
//  must change only its own field, never write the old last touch back.
//

import XCTest
@testable import StayInTouch

@MainActor
final class StalePersonWriteTests: XCTestCase {

    private struct NoRescheduling: NotificationRescheduling {
        func rescheduleAll() async {}
    }

    private var stack: CoreDataStack!
    private var people: CoreDataPersonRepository!
    private var touches: CoreDataTouchEventRepository!
    private var cadences: CoreDataCadenceRepository!
    private var groups: CoreDataGroupRepository!
    private var cadence: Cadence!
    private var otherCadence: Cadence!
    private var group: StayInTouch.Group!
    private var person: Person!
    private let longAgo = Date(timeIntervalSinceNow: -30 * 86_400)

    override func setUp() async throws {
        try await super.setUp()
        stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        people = CoreDataPersonRepository(context: stack.viewContext)
        touches = CoreDataTouchEventRepository(context: stack.viewContext)
        cadences = CoreDataCadenceRepository(context: stack.viewContext)
        groups = CoreDataGroupRepository(context: stack.viewContext)
        cadence = TestFactory.makeCadence(id: UUID())
        otherCadence = TestFactory.makeCadence(id: UUID())
        group = TestFactory.makeGroup(id: UUID(), name: "Sample Group")
        try cadences.batchSave([cadence, otherCadence])
        try groups.save(group)
        person = TestFactory.makePerson(name: "Sample Person", cadenceId: cadence.id, lastTouchAt: longAgo)
        person.snoozedUntil = Date(timeIntervalSinceNow: 5 * 86_400)
        person.customDueDate = Date(timeIntervalSinceNow: 6 * 86_400)
        try people.save(person)
    }

    private func makeDetail() -> PersonDetailViewModel {
        PersonDetailViewModel(
            person: person,
            personRepository: people,
            cadenceRepository: cadences,
            groupRepository: groups,
            touchRepository: touches
        )
    }

    /// The reminder's "Log Connection" action, as the app wires it.
    private func logFromReminder() async {
        await LogConnectionActionHandler.live(stack: stack, rescheduler: NoRescheduling())
            .handle(personId: person.id)
    }

    /// Puts the logged connection in the store with no notification, so an
    /// edit is tested against a screen that has had no chance to reload.
    private func logSilently() throws {
        let now = Date()
        let touch = TouchEvent(
            id: UUID(), personId: person.id, at: now, method: .other, notes: nil,
            timeOfDay: nil, createdAt: now, modifiedAt: now
        )
        try touches.save(touch)
        let stored = try XCTUnwrap(people.fetch(id: person.id))
        try people.save(BulkLogTouchUseCase.applyTouch(to: stored, event: touch, now: now))
    }

    private func assertLoggedConnectionSurvives(
        _ edit: String, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let stored = try XCTUnwrap(people.fetch(id: person.id), file: file, line: line)
        let lastTouch = try XCTUnwrap(stored.lastTouchAt, file: file, line: line)
        XCTAssertGreaterThan(lastTouch, longAgo.addingTimeInterval(86_400), "\(edit) wrote the old date back", file: file, line: line)
        XCTAssertEqual(stored.lastTouchMethod, .other, "\(edit) wrote the old method back", file: file, line: line)
    }

    // MARK: - Person Detail

    func testPausingAfterAReminderLogKeepsTheNewConnection() async throws {
        let detail = makeDetail()
        await logFromReminder()

        detail.togglePause()

        try assertLoggedConnectionSurvives("Pause")
        let stored = try XCTUnwrap(people.fetch(id: person.id))
        XCTAssertTrue(stored.isPaused)
        XCTAssertNil(stored.snoozedUntil, "logging cleared the snooze; pausing must not bring it back")
        XCTAssertNil(stored.customDueDate, "logging cleared the due date; pausing must not bring it back")
    }

    func testOpenDetailShowsAConnectionLoggedFromAReminder() async throws {
        let detail = makeDetail()
        XCTAssertTrue(detail.touchEvents.isEmpty)

        await logFromReminder()

        XCTAssertEqual(detail.touchEvents.count, 1)
        let shown = try XCTUnwrap(detail.person.lastTouchAt)
        XCTAssertGreaterThan(shown, longAgo.addingTimeInterval(86_400))
        XCTAssertNil(detail.person.snoozedUntil)
    }

    /// Every other edit on the screen, each against its own stale copy.
    func testEveryDetailEditStartsFromTheStoredPerson() throws {
        let edits: [(String, (PersonDetailViewModel) -> Void)] = [
            ("Pause", { $0.togglePause() }),
            ("Mute", { $0.setNotificationsMuted(true) }),
            ("Reminder time", { $0.setCustomBreachTime(LocalTime(hour: 8, minute: 0)) }),
            ("Restore defaults", { $0.restoreNotificationDefaults() }),
            ("Birthday", { $0.setBirthday(nil) }),
            ("Birthday reminders", { $0.setBirthdayNotificationsEnabled(false) }),
            ("Frequency", { [otherCadence] in $0.changeCadence(to: otherCadence!.id) }),
            ("Add group", { [group] in $0.addGroup(group!) }),
            ("Remove group", { [group] in $0.removeGroup(group!) }),
            ("Snooze", { $0.snooze(until: Date(timeIntervalSinceNow: 86_400)) }),
            ("Remove snooze", { $0.clearSnooze() }),
            ("Due date", { $0.setCustomDueDate(nil) }),
            ("Resume, skip date", { $0.resumeAndUpdateLastTouch(date: nil) }),
            ("Messenger", { $0.setPreferredMessenger(.whatsapp) }),
            ("Relink", { $0.relinkContact(cnIdentifier: "sample-id") }),
            ("Back-dated log", { [longAgo] in $0.logTouch(method: .call, notes: nil, date: longAgo.addingTimeInterval(60)) }),
        ]
        for (name, edit) in edits {
            try people.save(person)
            let detail = makeDetail()
            try logSilently()

            edit(detail)

            try assertLoggedConnectionSurvives(name)
        }
    }

    func testReloadIgnoresOtherPeopleAndKeepsAnUnsavedNotesDraft() throws {
        let detail = makeDetail()
        let draft = NextTouchNotesDraft(delay: .seconds(60)) { PersonConversationContextCard.save($0, to: detail) }
        draft.update("Ask about the trip")
        try logSilently()

        NotificationCenter.default.post(name: .personDidChange, object: UUID())
        XCTAssertTrue(detail.touchEvents.isEmpty, "someone else's change is not this screen's")

        NotificationCenter.default.post(name: .personDidChange, object: person.id)
        XCTAssertEqual(detail.touchEvents.count, 1)

        draft.flush()
        XCTAssertEqual(people.fetch(id: person.id)?.nextTouchNotes, "Ask about the trip")
        try assertLoggedConnectionSurvives("Notes")
    }

    // MARK: - Settings lists that hold a loaded copy

    func testListScreensStartFromTheStoredPerson() throws {
        let edits: [(String, () -> () -> Void)] = [
            ("Group: remove", { [self] in
                let sut = GroupContactsViewModel(group: group, personRepository: people)
                return { sut.removeGroup(from: self.person) }
            }),
            ("Group: add", { [self] in
                let sut = GroupContactsViewModel(group: group, personRepository: people)
                return { sut.addGroup(to: [self.person.id]) }
            }),
            ("Frequency: move", { [self] in
                let sut = CadenceContactsViewModel(cadence: cadence, personRepository: people, cadenceRepository: cadences)
                return { sut.movePerson(self.person, to: self.otherCadence.id) }
            }),
            ("Frequency: add", { [self] in
                let sut = CadenceContactsViewModel(cadence: otherCadence, personRepository: people, cadenceRepository: cadences)
                return { sut.addPeople([self.person.id]) }
            }),
            ("Snoozed: remove snooze", { [self] in
                let sut = SnoozedContactsViewModel(personRepository: people)
                return { sut.unsnooze(self.person) }
            }),
            ("Paused: resume, skip date", { [self] in
                let sut = PausedContactsViewModel(personRepository: people, touchEventRepository: MockTouchEventRepository())
                return { sut.resume(self.person, lastTouchAt: nil) }
            }),
        ]
        for (name, load) in edits {
            try people.save(person)
            let edit = load()
            try logSilently()

            edit()

            try assertLoggedConnectionSurvives(name)
        }
    }
}
