//
//  PersonDetailViewModelTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/24/26.
//

import XCTest
@testable import StayInTouch

@MainActor
final class PersonDetailViewModelTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var cadenceRepo: MockCadenceRepository!
    private var groupRepo: MockGroupRepository!
    private var touchRepo: MockTouchEventRepository!
    private var cadence: Cadence!
    private var person: Person!
    private var sut: PersonDetailViewModel!

    override func setUp() async throws {
        try await super.setUp()
        let cadenceId = UUID()
        cadence = TestFactory.makeCadence(id: cadenceId)
        person = TestFactory.makePerson(cadenceId: cadenceId)

        personRepo = MockPersonRepository()
        personRepo.people = [person]
        cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [cadence]
        groupRepo = MockGroupRepository()
        touchRepo = MockTouchEventRepository()

        sut = PersonDetailViewModel(
            person: person,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )
    }

    // MARK: - Load

    func testLoadPopulatesGroupsTagsEvents() {
        let group = TestFactory.makeGroup()
        groupRepo.groups = [group]
        let touch = TestFactory.makeTouchEvent(personId: person.id)
        touchRepo.events = [touch]

        sut.load()

        XCTAssertEqual(sut.cadences.count, 1)
        XCTAssertEqual(sut.groups.count, 1)
        XCTAssertEqual(sut.availableGroups.count, 1)
        XCTAssertEqual(sut.touchEvents.count, 1)
    }

    // MARK: - Touch Logging

    func testLogTouchCreatesTouchEvent() {
        let fixedDate = Date()

        sut.logTouch(method: .call, notes: "Caught up", date: fixedDate)

        XCTAssertEqual(touchRepo.savedEvents.count, 1)
        XCTAssertEqual(touchRepo.savedEvents.first?.method, .call)
        XCTAssertEqual(touchRepo.savedEvents.first?.notes, "Caught up")
        XCTAssertEqual(sut.person.lastTouchAt, fixedDate)
        XCTAssertEqual(sut.person.lastTouchMethod, .call)
        XCTAssertEqual(sut.person.lastTouchNotes, "Caught up")
        XCTAssertEqual(sut.touchEvents.count, 1)
    }

    func testLogTouchClearsSnooze() {
        let cadenceId = cadence.id
        let snoozedPerson = TestFactory.makePerson(
            cadenceId: cadenceId,
            snoozedUntil: Date().addingTimeInterval(86400)
        )
        personRepo.people = [snoozedPerson]

        let vm = PersonDetailViewModel(
            person: snoozedPerson,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        vm.logTouch(method: .text, notes: nil, date: Date())

        XCTAssertNil(vm.person.snoozedUntil)
    }

    func testLogTouchReportsSuccessOnlyWhenSaved() {
        XCTAssertTrue(sut.logTouch(method: .call, notes: nil, date: Date()))

        struct SaveFailure: Error {}
        touchRepo.saveError = SaveFailure()
        XCTAssertFalse(sut.logTouch(method: .call, notes: nil, date: Date()))
    }

    func testSaveNewTouchReturnsTheSavedEventSoUndoTargetsIt() {
        // An older real touch already exists; Undo must never point at it.
        sut.logTouch(method: .call, notes: "real", date: Date().addingTimeInterval(-86400))
        let older = touchRepo.savedEvents.last

        let created = sut.saveNewTouch(method: .text, notes: nil, date: Date())

        XCTAssertNotNil(created)
        XCTAssertNotEqual(created?.id, older?.id)
        XCTAssertEqual(touchRepo.savedEvents.last?.id, created?.id)
    }

    func testSaveNewTouchReturnsNilWhenSaveFails() {
        sut.logTouch(method: .call, notes: "real", date: Date().addingTimeInterval(-86400))
        let eventsBefore = sut.touchEvents

        struct SaveFailure: Error {}
        touchRepo.saveError = SaveFailure()
        let created = sut.saveNewTouch(method: .text, notes: nil, date: Date())

        XCTAssertNil(created, "no event means no Undo is armed")
        XCTAssertEqual(sut.touchEvents, eventsBefore)
    }

    func testLogTouchWithTimeOfDay() {
        sut.logTouch(method: .irl, notes: nil, date: Date(), timeOfDay: .evening)

        XCTAssertEqual(touchRepo.savedEvents.first?.timeOfDay, .evening)
    }

    func testUpdateTouchModifiesExistingEvent() {
        let touch = TestFactory.makeTouchEvent(personId: person.id, method: .call, notes: "Original")
        touchRepo.events = [touch]
        sut.load()

        sut.updateTouch(touch, method: .text, notes: "Updated")

        let updated = touchRepo.events.first { $0.id == touch.id }
        XCTAssertEqual(updated?.method, .text)
        XCTAssertEqual(updated?.notes, "Updated")
    }

    func testUpdateMostRecentTouchUpdatesPersonLastTouch() {
        let touch = TestFactory.makeTouchEvent(personId: person.id, at: Date(), method: .call)
        touchRepo.events = [touch]
        sut.load()

        sut.updateTouch(touch, method: .email, notes: "Email follow-up")

        XCTAssertEqual(sut.person.lastTouchMethod, .email)
        XCTAssertEqual(sut.person.lastTouchNotes, "Email follow-up")
    }

    func testUpdateOlderTouchDoesNotChangePersonLastTouch() {
        let now = Date()
        let olderTouch = TestFactory.makeTouchEvent(
            personId: person.id,
            at: now.addingTimeInterval(-86400),
            method: .call
        )
        let newerTouch = TestFactory.makeTouchEvent(
            personId: person.id,
            at: now,
            method: .text
        )
        touchRepo.events = [olderTouch, newerTouch]

        // Need to set person's lastTouch to the newer touch first
        sut.logTouch(method: .text, notes: nil, date: now)

        // Clear saved events and reset
        touchRepo.savedEvents = []
        touchRepo.events = [olderTouch, newerTouch]
        sut.load()

        sut.updateTouch(olderTouch, method: .irl, notes: "Changed older")

        // Person's lastTouch should still reflect the newer touch
        XCTAssertEqual(sut.person.lastTouchMethod, .text)
    }

    func testDeleteTouchRollsBackToOlderTouch() {
        let now = Date()
        let olderDate = now.addingTimeInterval(-86400)
        let olderTouch = TestFactory.makeTouchEvent(
            personId: person.id,
            at: olderDate,
            method: .call,
            notes: "Older"
        )
        let newerTouch = TestFactory.makeTouchEvent(
            personId: person.id,
            at: now,
            method: .text,
            notes: "Newer"
        )
        touchRepo.events = [olderTouch, newerTouch]
        sut.load()

        sut.deleteTouch(newerTouch)

        XCTAssertEqual(sut.person.lastTouchAt, olderDate)
        XCTAssertEqual(sut.person.lastTouchMethod, .call)
        XCTAssertEqual(sut.person.lastTouchNotes, "Older")
        XCTAssertEqual(sut.touchEvents.count, 1)
    }

    /// The quick-action Undo toast can outlive the detail screen (#452), so
    /// deleting a touch must not write back the screen's stale copy over an
    /// edit made elsewhere in the meantime.
    func testDeleteTouchKeepsAnEditMadeElsewhere() {
        let touch = TestFactory.makeTouchEvent(personId: person.id)
        touchRepo.events = [touch]
        sut.load()

        var editedElsewhere = person!
        editedElsewhere.nickname = "Kit"
        personRepo.people = [editedElsewhere]

        sut.deleteTouch(touch)

        XCTAssertEqual(personRepo.fetch(id: person.id)?.nickname, "Kit")
        XCTAssertNil(personRepo.fetch(id: person.id)?.lastTouchAt)
    }

    func testDeleteOnlyTouchClearsPersonLastTouch() {
        let touch = TestFactory.makeTouchEvent(personId: person.id)
        touchRepo.events = [touch]
        sut.load()

        sut.deleteTouch(touch)

        XCTAssertNil(sut.person.lastTouchAt)
        XCTAssertNil(sut.person.lastTouchMethod)
        XCTAssertNil(sut.person.lastTouchNotes)
        XCTAssertTrue(sut.touchEvents.isEmpty)
    }

    // MARK: - Cadence Assignment

    func testChangeCadenceUpdatesPerson() {
        let newCadence = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        cadenceRepo.cadences.append(newCadence)

        sut.changeCadence(to: newCadence.id)

        XCTAssertEqual(sut.person.cadenceId, newCadence.id)
        XCTAssertEqual(sut.cadence?.id, newCadence.id)
    }

    func testChangeCadenceSetsCadenceAddedAt() {
        let newCadence = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        cadenceRepo.cadences.append(newCadence)

        // Create person without cadenceAddedAt
        var freshPerson = TestFactory.makePerson(cadenceId: cadence.id)
        freshPerson.cadenceAddedAt = nil
        personRepo.people = [freshPerson]

        let vm = PersonDetailViewModel(
            person: freshPerson,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        vm.changeCadence(to: newCadence.id)

        XCTAssertNotNil(vm.person.cadenceAddedAt)
    }

    // MARK: - Contact Deletion

    func testDeletePersonCallsRepositoryDelete() {
        sut.deletePerson()

        XCTAssertTrue(personRepo.deletedIds.contains(person.id))
    }

    func testDeletePersonPostsNotification() {
        let personId = person.id
        let expectation = expectation(forNotification: .personDidChange, object: nil) { notification in
            notification.object as? UUID == personId
        }

        sut.deletePerson()

        wait(for: [expectation], timeout: 1.0)
    }

    func testDeletePersonCascadesDeletesTouchEvents() {
        let event1 = TestFactory.makeTouchEvent(personId: person.id, method: .call)
        let event2 = TestFactory.makeTouchEvent(personId: person.id, method: .text)
        let event3 = TestFactory.makeTouchEvent(personId: person.id, method: .email)
        touchRepo.events = [event1, event2, event3]

        sut.deletePerson()

        XCTAssertTrue(touchRepo.deletedIds.contains(event1.id))
        XCTAssertTrue(touchRepo.deletedIds.contains(event2.id))
        XCTAssertTrue(touchRepo.deletedIds.contains(event3.id))
        XCTAssertEqual(touchRepo.deletedIds.count, 3, "All 3 touch events should be cascade deleted")
        XCTAssertTrue(personRepo.deletedIds.contains(person.id), "Person should also be deleted")
    }

    func testDeletePersonWithNoTouchEventsStillDeletesPerson() {
        touchRepo.events = []

        sut.deletePerson()

        XCTAssertTrue(touchRepo.deletedIds.isEmpty, "No touch events to delete")
        XCTAssertTrue(personRepo.deletedIds.contains(person.id), "Person should still be deleted")
    }

    // MARK: - Tags

    func testAddTagAppendsToTagIds() {
        let group = TestFactory.makeGroup()
        groupRepo.groups = [group]
        sut.load()

        sut.addGroup(group)

        XCTAssertTrue(sut.person.groupIds.contains(group.id))
    }

    func testAddDuplicateTagIsNoOp() {
        let group = TestFactory.makeGroup()
        groupRepo.groups = [group]
        sut.load()

        sut.addGroup(group)
        sut.addGroup(group)

        XCTAssertEqual(sut.person.groupIds.filter { $0 == group.id }.count, 1)
    }

    func testRemoveTagRemovesFromTagIds() {
        let group = TestFactory.makeGroup()
        groupRepo.groups = [group]
        person.groupIds = [group.id]
        personRepo.people = [person]
        sut = PersonDetailViewModel(
            person: person,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        sut.removeGroup(group)

        XCTAssertFalse(sut.person.groupIds.contains(group.id))
    }

    // MARK: - Pause / Mute

    func testTogglePauseFlipsPausedState() {
        XCTAssertFalse(sut.person.isPaused)

        sut.togglePause()
        XCTAssertTrue(sut.person.isPaused)

        sut.togglePause()
        XCTAssertFalse(sut.person.isPaused)
    }

    func testSetNotificationsMuted() {
        sut.setNotificationsMuted(true)
        XCTAssertTrue(sut.person.notificationsMuted)

        sut.setNotificationsMuted(false)
        XCTAssertFalse(sut.person.notificationsMuted)
    }

    // MARK: - Snooze

    func testSnoozeAndClearSnooze() {
        let futureDate = Date().addingTimeInterval(86400 * 7)

        sut.snooze(until: futureDate)
        XCTAssertEqual(sut.person.snoozedUntil, futureDate)

        sut.clearSnooze()
        XCTAssertNil(sut.person.snoozedUntil)
    }

    // MARK: - Resume

    func testResumeAndUpdateLastTouchLogsEvent() {
        let resumeDate = Date()
        let pausedPerson = TestFactory.makePerson(cadenceId: cadence.id, isPaused: true)
        personRepo.people = [pausedPerson]

        let vm = PersonDetailViewModel(
            person: pausedPerson,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        vm.resumeAndUpdateLastTouch(date: resumeDate)

        XCTAssertFalse(vm.person.isPaused)
        XCTAssertEqual(vm.person.lastTouchAt, resumeDate)
        XCTAssertEqual(vm.person.lastTouchMethod, .other)
        XCTAssertEqual(vm.person.lastTouchNotes, "Resumed tracking")
        XCTAssertEqual(touchRepo.savedEvents.count, 1)
    }

    // MARK: - Birthday

    func testSetBirthdayPersistsAndPublishes() {
        let birthday = Birthday(month: 3, day: 15, year: nil)
        sut.setBirthday(birthday)

        XCTAssertEqual(sut.person.birthday, birthday)
        XCTAssertEqual(personRepo.savedPersons.last?.birthday, birthday)
    }

    func testClearBirthdayRemovesIt() {
        let personWithBirthday = TestFactory.makePerson(cadenceId: cadence.id, birthday: Birthday(month: 7, day: 4, year: nil))
        personRepo.people = [personWithBirthday]

        let vm = PersonDetailViewModel(
            person: personWithBirthday,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        vm.setBirthday(nil)
        XCTAssertNil(vm.person.birthday)
    }

    /// The history puts a Morning text above an afternoon call with no time of
    /// day, but the call is the last connection (#582).
    func testEditingOneOfTwoSameDayTouches_movesTheHeadlineOnlyForTheLatest() {
        let morning = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-50_000)
        let call = TestFactory.makeTouchEvent(personId: UUID(), at: morning.addingTimeInterval(3_600), method: .call)
        let text = TestFactory.makeTouchEvent(personId: call.personId, at: morning, method: .text, timeOfDay: .morning)
        let person = TestFactory.makePerson(
            id: call.personId, cadenceId: cadence.id, lastTouchAt: call.at, lastTouchMethod: .call
        )
        personRepo.people = [person]
        touchRepo.events = [text, call]
        let vm = PersonDetailViewModel(
            person: person, personRepository: personRepo, cadenceRepository: cadenceRepo,
            groupRepository: groupRepo, touchRepository: touchRepo
        )
        XCTAssertEqual(vm.touchEvents.first?.id, text.id)

        vm.updateTouch(text, method: .email, notes: nil, timeOfDay: .morning)
        XCTAssertEqual(personRepo.fetch(id: person.id)?.lastTouchMethod, .call)

        vm.updateTouch(call, method: .irl, notes: "Lunch")
        XCTAssertEqual(personRepo.fetch(id: person.id)?.lastTouchMethod, .irl)
        XCTAssertEqual(personRepo.fetch(id: person.id)?.lastTouchNotes, "Lunch")
    }

    func testDisplayBirthdayPrefersManualOverride() {
        let manual = Birthday(month: 1, day: 1, year: nil)
        let contact = Birthday(month: 7, day: 4, year: 1990)
        let personWithBirthday = TestFactory.makePerson(cadenceId: cadence.id, birthday: manual)
        personRepo.people = [personWithBirthday]

        let vm = PersonDetailViewModel(
            person: personWithBirthday,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )
        vm.contactBirthday = contact

        XCTAssertEqual(vm.displayBirthday, manual)
    }

    func testDisplayBirthdayFallsBackToContactBirthday() {
        XCTAssertNil(sut.person.birthday)

        let contactBday = Birthday(month: 7, day: 4, year: 1990)
        sut.contactBirthday = contactBday

        XCTAssertEqual(sut.displayBirthday, contactBday)
    }

    /// The button is offered only where it changes the birthday (#581).
    func testClearBirthday_isOfferedOnlyWhenItChangesTheBirthday() {
        let march3 = Birthday(month: 3, day: 3, year: nil), march30 = Birthday(month: 3, day: 30, year: 1990)
        XCTAssertNil(sut.clearBirthdayAction)

        sut.contactBirthday = march30
        XCTAssertNil(sut.clearBirthdayAction, "only in Contacts")

        sut.setBirthday(Birthday(month: 3, day: 30, year: nil))
        XCTAssertNil(sut.clearBirthdayAction, "the same day in both")

        sut.setBirthday(march3)
        XCTAssertEqual(sut.clearBirthdayAction, .useContacts)
        sut.setBirthday(nil)
        XCTAssertEqual(sut.displayBirthday, march30)

        sut.setBirthday(march3)
        sut.contactBirthday = nil
        XCTAssertEqual(sut.clearBirthdayAction, .remove)
        sut.setBirthday(nil)
        XCTAssertNil(sut.displayBirthday)
    }

    func testDisplayBirthdayIsNilWhenNeitherSourceSet() {
        XCTAssertNil(sut.person.birthday)
        XCTAssertNil(sut.contactBirthday)
        XCTAssertNil(sut.displayBirthday)
    }

    // MARK: - Load Refreshes Person From Repository

    func testLoadRefreshesPersonFromRepository() {
        // Simulate Fresh Start: person was overdue, then an external
        // process (executeFreshStart) updated lastTouchAt in the repo.
        let overduePerson = TestFactory.makePerson(
            cadenceId: cadence.id,
            lastTouchAt: Calendar.current.date(byAdding: .day, value: -30, to: Date())
        )
        personRepo.people = [overduePerson]

        let vm = PersonDetailViewModel(
            person: overduePerson,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        // Verify initially overdue
        let statusBefore = FrequencyCalculator().status(for: vm.person, in: [cadence])
        XCTAssertEqual(statusBefore, .overdue)

        // External update (simulates executeFreshStart's batchSave)
        var refreshed = overduePerson
        refreshed.lastTouchAt = Date()
        refreshed.modifiedAt = Date()
        personRepo.people = [refreshed]

        // Simulate .onAppear calling load()
        vm.load()

        let statusAfter = FrequencyCalculator().status(for: vm.person, in: [cadence])
        XCTAssertEqual(statusAfter, .onTrack,
            "After load(), person should reflect the updated lastTouchAt from the repository")
    }

    // MARK: - Preview Mode

    func test_previewMode_loadServesInjectedValues_doesNotHitRepos() {
        let demoCadence = TestFactory.makeCadence(name: "Close Friends", frequencyDays: 14)
        let demoTag = TestFactory.makeGroup(name: "College")
        let demoTouches = [TestFactory.makeTouchEvent(personId: person.id)]
        let previewData = PersonDetailViewModel.PreviewData(
            cadence: demoCadence,
            cadences: [demoCadence],
            groups: [demoTag],
            touchEvents: demoTouches,
            phone: nil,
            email: nil,
            contactBirthday: nil
        )

        personRepo.people = [] // empty real repo
        cadenceRepo.cadences = []
        groupRepo.groups = []
        touchRepo.events = []

        let previewVM = PersonDetailViewModel(
            person: person,
            mode: .preview(previewData),
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        XCTAssertTrue(previewVM.isPreview)
        XCTAssertEqual(previewVM.cadence?.name, "Close Friends")
        XCTAssertEqual(previewVM.cadences.count, 1)
        XCTAssertEqual(previewVM.groups.first?.name, "College")
        XCTAssertEqual(previewVM.touchEvents.count, 1)
    }

    func test_previewMode_mutations_areNoOps() {
        let demoCadence = TestFactory.makeCadence()
        let previewData = PersonDetailViewModel.PreviewData(
            cadence: demoCadence,
            cadences: [demoCadence],
            groups: [],
            touchEvents: [],
            phone: nil,
            email: nil,
            contactBirthday: nil
        )

        let previewVM = PersonDetailViewModel(
            person: person,
            mode: .preview(previewData),
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        previewVM.logTouch(method: .call, notes: "Should not save", date: Date())
        previewVM.togglePause()
        previewVM.snooze(until: Date().addingTimeInterval(86_400))
        previewVM.setBirthday(Birthday(month: 1, day: 1, year: nil))
        previewVM.changeCadence(to: UUID())
        previewVM.deletePerson()

        XCTAssertEqual(touchRepo.savedEvents.count, 0)
        XCTAssertEqual(personRepo.savedPersons.count, 0)
        XCTAssertEqual(personRepo.deletedIds.count, 0)
        XCTAssertFalse(previewVM.person.isPaused)
        XCTAssertNil(previewVM.person.snoozedUntil)
        XCTAssertNil(previewVM.person.birthday)
    }

    func test_previewMode_openAction_returnsNil() {
        let demoCadence = TestFactory.makeCadence()
        let previewData = PersonDetailViewModel.PreviewData(
            cadence: demoCadence,
            cadences: [demoCadence],
            groups: [],
            touchEvents: [],
            phone: "+15551234567",
            email: "alex@example.com",
            contactBirthday: nil
        )
        let previewVM = PersonDetailViewModel(
            person: person,
            mode: .preview(previewData),
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchRepository: touchRepo
        )

        XCTAssertNil(previewVM.routeAction(.call))
        XCTAssertNil(previewVM.routeAction(.faceTime))
        XCTAssertNil(previewVM.routeAction(.message(explicit: nil)))
        XCTAssertNil(previewVM.openEmailAction())
        XCTAssertNil(previewVM.routeActionWithValue(.call, value: "+15551234567"))
    }

    // MARK: - In-Place Updates (Issue #311 / E1)

    /// Simple field mutations (toggle pause, mute notifications, etc.) used to
    /// trigger a full `load()`, refetching cadences, groups, and touch events.
    /// In-place updates only touch caches whose inputs actually changed.
    func test_simpleMutation_doesNotRefetchUnrelatedState() {
        // Reset counters after init's load() call.
        cadenceRepo.fetchAllCallCount = 0
        touchRepo.fetchAllForPersonCallCount = 0

        sut.setNotificationsMuted(true)

        XCTAssertTrue(sut.person.notificationsMuted, "Mutation should still update person in place")
        XCTAssertEqual(cadenceRepo.fetchAllCallCount, 0,
            "Toggling notifications-muted should not refetch all cadences")
        XCTAssertEqual(touchRepo.fetchAllForPersonCallCount, 0,
            "Toggling notifications-muted should not refetch touch events")
    }

    func test_togglePause_doesNotRefetchUnrelatedState() {
        cadenceRepo.fetchAllCallCount = 0
        touchRepo.fetchAllForPersonCallCount = 0

        sut.togglePause()

        XCTAssertTrue(sut.person.isPaused)
        XCTAssertEqual(cadenceRepo.fetchAllCallCount, 0)
        XCTAssertEqual(touchRepo.fetchAllForPersonCallCount, 0)
    }

    func test_changeCadence_refreshesCadenceCache() {
        let newCadence = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        cadenceRepo.cadences.append(newCadence)

        sut.changeCadence(to: newCadence.id)

        // Cadence cache should reflect the new selection without a full reload.
        XCTAssertEqual(sut.cadence?.id, newCadence.id)
        XCTAssertEqual(sut.person.cadenceId, newCadence.id)
    }

    func test_addGroup_refreshesAvailableGroups() {
        let groupA = TestFactory.makeGroup(name: "A")
        let groupB = TestFactory.makeGroup(name: "B")
        groupRepo.groups = [groupA, groupB]
        sut.load()

        XCTAssertEqual(sut.availableGroups.count, 2)

        sut.addGroup(groupA)

        XCTAssertTrue(sut.person.groupIds.contains(groupA.id))
        XCTAssertEqual(sut.availableGroups.count, 1, "availableGroups should refresh in-place when groupIds changes")
        XCTAssertEqual(sut.availableGroups.first?.id, groupB.id)
    }

    // MARK: - New group from the group manager (P20, #463)

    func test_createGroup_savesItAndAddsThePerson() {
        XCTAssertTrue(sut.groups.isEmpty)
        let group = TestFactory.makeGroup(name: "Climbing")

        let created = sut.createGroup(group)

        XCTAssertTrue(created)
        XCTAssertEqual(groupRepo.groups.map(\.id), [group.id])
        XCTAssertEqual(sut.groups.map(\.id), [group.id])
        XCTAssertTrue(sut.person.groupIds.contains(group.id))
        XCTAssertTrue(personRepo.people.first { $0.id == person.id }?.groupIds.contains(group.id) ?? false)
    }
}
