//
//  PersonRemovalTests.swift
//  StayInTouchTests
//
//  Issue #406: removing a contact deletes at once and hands back a snapshot,
//  so the undo lives in the Home toast instead of the detail view. Closing the
//  detail sheet can then neither lose nor force a pending removal.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class PersonRemovalTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var touchRepo: MockTouchEventRepository!
    private var person: Person!

    override func setUp() async throws {
        try await super.setUp()
        person = TestFactory.makePerson(name: "Sample Person")
        personRepo = MockPersonRepository()
        personRepo.people = [person]
        touchRepo = MockTouchEventRepository()
    }

    private var useCase: PersonRemovalUseCase {
        PersonRemovalUseCase(store: RepositoryPersonRemovalStore(
            personRepository: personRepo, touchEventRepository: touchRepo
        ))
    }

    // MARK: - Use case

    func test_remove_deletesPersonAndEventsAndReturnsSnapshot() throws {
        let e1 = TestFactory.makeTouchEvent(personId: person.id, method: .call)
        let e2 = TestFactory.makeTouchEvent(personId: person.id, method: .text)
        touchRepo.events = [e1, e2]

        let removed = try useCase.remove(person)

        XCTAssertEqual(removed.person, person)
        XCTAssertEqual(Set(removed.touchEvents.map(\.id)), [e1.id, e2.id])
        XCTAssertTrue(personRepo.deletedIds.contains(person.id))
        XCTAssertEqual(Set(touchRepo.deletedIds), [e1.id, e2.id])
    }

    func test_restore_savesPersonAndEventsBack() throws {
        let e1 = TestFactory.makeTouchEvent(personId: person.id, method: .call)
        touchRepo.events = [e1]
        let removed = try useCase.remove(person)

        try useCase.restore(removed)

        XCTAssertEqual(personRepo.fetch(id: person.id), person)
        XCTAssertEqual(touchRepo.fetch(id: e1.id), e1)
    }

    func test_restore_postsPersonDidChange() throws {
        let removed = try useCase.remove(person)
        let personId = person.id
        let exp = expectation(forNotification: .personDidChange, object: nil) {
            $0.object as? UUID == personId
        }

        try useCase.restore(removed)

        wait(for: [exp], timeout: 1.0)
    }

    // MARK: - View model

    func test_viewModelRemovePerson_deletesImmediatelyAndReturnsSnapshot() {
        let sut = makeViewModel()

        let removed = sut.removePerson()

        XCTAssertEqual(removed?.person.id, person.id)
        XCTAssertTrue(personRepo.deletedIds.contains(person.id),
                      "Removal must not wait on the view: closing the sheet can't lose it")
    }

    func test_viewModelRemovePerson_previewModeIsNoOp() {
        let cadence = TestFactory.makeCadence(id: person.cadenceId)
        let data = PersonDetailViewModel.PreviewData(
            cadence: cadence, cadences: [cadence], groups: [], touchEvents: [],
            phone: nil, email: nil, contactBirthday: nil
        )
        let sut = PersonDetailViewModel(
            person: person,
            mode: .preview(data),
            personRepository: personRepo,
            cadenceRepository: MockCadenceRepository(),
            groupRepository: MockGroupRepository(),
            touchRepository: touchRepo
        )

        XCTAssertNil(sut.removePerson())
        XCTAssertTrue(personRepo.deletedIds.isEmpty)
    }

    // MARK: - Presentation

    func test_inlineSettings_onlyInPreviewMode() {
        let cadence = TestFactory.makeCadence(id: person.cadenceId)
        let data = PersonDetailViewModel.PreviewData(
            cadence: cadence, cadences: [cadence], groups: [], touchEvents: [],
            phone: nil, email: nil, contactBirthday: nil
        )
        XCTAssertFalse(PersonDetailView.showsInlineSettings(for: .normal),
                       "Normal mode reaches Contact Settings from the toolbar Edit button")
        XCTAssertTrue(PersonDetailView.showsInlineSettings(for: .preview(data)),
                      "The walkthrough anchors on the inline settings rows")
    }

    func test_removedToastMessage_namesThePerson() {
        XCTAssertEqual(PersonDetailView.removedToastMessage(for: person, showsNicknames: true), "Removed Sample Person")
    }

    func test_removedToastMessage_usesNicknameWhenShown() {
        var nicknamed = person!
        nicknamed.nickname = "Sam"
        XCTAssertEqual(PersonDetailView.removedToastMessage(for: nicknamed, showsNicknames: true), "Removed Sam")
        XCTAssertEqual(PersonDetailView.removedToastMessage(for: nicknamed, showsNicknames: false), "Removed Sample Person")
    }

    private func makeViewModel() -> PersonDetailViewModel {
        PersonDetailViewModel(
            person: person,
            personRepository: personRepo,
            cadenceRepository: MockCadenceRepository(),
            groupRepository: MockGroupRepository(),
            touchRepository: touchRepo
        )
    }

    // MARK: - Atomic Core Data store

    func test_coreDataStore_removeIsOneSaveAndRestoreIsOneSave() throws {
        let context = CoreDataTestStack().container.viewContext
        let people = CoreDataPersonRepository(context: context)
        let events = CoreDataTouchEventRepository(context: context)
        let e1 = TestFactory.makeTouchEvent(personId: person.id, method: .call)
        let e2 = TestFactory.makeTouchEvent(personId: person.id, method: .text)
        try people.save(person)
        try events.batchSave([e1, e2])
        let store = CoreDataPersonRemovalStore(context: context)

        // performAndWait delivers the notification synchronously on this thread.
        final class Counter: @unchecked Sendable { var value = 0 }
        let counter = Counter()
        let token = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave, object: context, queue: nil
        ) { _ in counter.value += 1 }
        defer { NotificationCenter.default.removeObserver(token) }

        let removed = try store.remove(person)

        XCTAssertEqual(counter.value, 1, "Events and person must go in one save")
        XCTAssertNil(people.fetch(id: person.id))
        XCTAssertTrue(events.fetchAll(for: person.id).isEmpty)
        XCTAssertEqual(Set(removed.touchEvents.map(\.id)), [e1.id, e2.id])

        try store.restore(removed)

        XCTAssertEqual(counter.value, 2, "Restore must be one save too")
        XCTAssertEqual(people.fetch(id: person.id)?.id, person.id)
        XCTAssertEqual(Set(events.fetchAll(for: person.id).map(\.id)), [e1.id, e2.id])
    }

    func test_coreDataStore_removeLeavesOtherPeoplesEventsAlone() throws {
        let context = CoreDataTestStack().container.viewContext
        let people = CoreDataPersonRepository(context: context)
        let events = CoreDataTouchEventRepository(context: context)
        let other = TestFactory.makePerson(name: "Other Person")
        let otherEvent = TestFactory.makeTouchEvent(personId: other.id, method: .call)
        try people.save(person)
        try people.save(other)
        try events.save(otherEvent)

        _ = try CoreDataPersonRemovalStore(context: context).remove(person)

        XCTAssertNotNil(people.fetch(id: other.id))
        XCTAssertEqual(events.fetchAll(for: other.id).map(\.id), [otherEvent.id])
    }

    // MARK: - Snapshot freshness (#406 review)

    func test_remove_snapshotsTheStoredPersonNotTheCallersCopy() throws {
        let touchedAt = Date(timeIntervalSince1970: 1_800_000_000)
        var stored = person!
        stored.lastTouchAt = touchedAt
        personRepo.people = [stored]

        let removed = try useCase.remove(person)

        XCTAssertEqual(removed.person.lastTouchAt, touchedAt)
    }

    func test_coreDataStore_snapshotSeesWritesFromAnotherContext() throws {
        let stack = CoreDataTestStack()
        let context = stack.container.viewContext
        let people = CoreDataPersonRepository(context: context)
        try people.save(person)
        // Keep the object registered in the view context, as an open screen does.
        let registered = try XCTUnwrap(context.fetch(PersonEntity.fetchRequest()).first)
        XCTAssertNil(registered.lastTouchAt)

        let touchedAt = Date(timeIntervalSince1970: 1_800_000_000)
        var touched = person!
        touched.lastTouchAt = touchedAt
        try CoreDataPersonRepository(context: stack.container.newBackgroundContext()).save(touched)

        let removed = try CoreDataPersonRemovalStore(context: context).remove(person)

        XCTAssertEqual(removed.person.lastTouchAt, touchedAt)
        withExtendedLifetime(registered) {}
    }

    // MARK: - A removed person stays removed (#406 review)

    func test_viewModel_ignoresEditsAfterRemoval() {
        let sut = makeViewModel()
        _ = sut.removePerson()
        let savesAfterRemoval = personRepo.savedPersons.count

        sut.saveNextTouchNotes("Ask about the trip")
        sut.logTouch(method: .call, notes: nil, date: Date())
        sut.resumeAndUpdateLastTouch(date: Date())

        XCTAssertEqual(personRepo.savedPersons.count, savesAfterRemoval)
        XCTAssertNil(personRepo.fetch(id: person.id))
        XCTAssertTrue(touchRepo.events.isEmpty)
    }

    func test_removalRunsOnlyOnceNoAlertIsUp() {
        XCTAssertFalse(PersonDetailView.isRemovalReady(requested: false, alert: nil, settingsAlert: nil))
        XCTAssertFalse(PersonDetailView.isRemovalReady(requested: true, alert: .removeConfirm, settingsAlert: nil))
        XCTAssertFalse(PersonDetailView.isRemovalReady(requested: true, alert: nil, settingsAlert: .removeConfirm))
        XCTAssertTrue(PersonDetailView.isRemovalReady(requested: true, alert: nil, settingsAlert: nil))
    }

    // MARK: - Toast timing

    func test_toastDuration_extendsOnlyForActionUnderVoiceOver() {
        XCTAssertEqual(ToastCenter.displayDuration(hasAction: true, voiceOverRunning: false), 5)
        XCTAssertEqual(ToastCenter.displayDuration(hasAction: false, voiceOverRunning: true), 5)
        XCTAssertEqual(ToastCenter.displayDuration(hasAction: true, voiceOverRunning: true), 10)
    }
}
