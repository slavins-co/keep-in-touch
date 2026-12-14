//
//  PersonRemovalTests.swift
//  StayInTouchTests
//
//  Issue #406: removing a contact deletes at once and hands back a snapshot,
//  so the undo lives in the Home toast instead of the detail view. Closing the
//  detail sheet can then neither lose nor force a pending removal.
//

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
        PersonRemovalUseCase(personRepository: personRepo, touchEventRepository: touchRepo)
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
        XCTAssertEqual(PersonDetailView.removedToastMessage(for: person), "Removed Sample Person")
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
}
