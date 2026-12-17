//
//  PostmarkLandingTests.swift
//  StayInTouchTests
//
//  #473 (P37, P39): the postmark lands only after the log sheet's save
//  succeeds and the sheet has closed; the haptic triggers fire only on the
//  outcomes they name.
//

import XCTest
@testable import StayInTouch

@MainActor
final class PostmarkLandingTests: XCTestCase {
    private var touchRepo: MockTouchEventRepository!
    private var sut: PersonDetailViewModel!

    override func setUp() async throws {
        try await super.setUp()
        let cadence = TestFactory.makeCadence()
        let person = TestFactory.makePerson(cadenceId: cadence.id)
        let personRepo = MockPersonRepository()
        personRepo.people = [person]
        let cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [cadence]
        touchRepo = MockTouchEventRepository()
        touchRepo.events = [TestFactory.makeTouchEvent(personId: person.id, at: Date().addingTimeInterval(-10 * 86400), method: .email)]
        sut = PersonDetailViewModel(
            person: person,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: MockGroupRepository(),
            touchRepository: touchRepo
        )
        sut.load()
    }

    // MARK: - P37

    func test_successfulSheetSave_holdsTheOldPostmarkUntilTheLandingStarts() {
        let before = sut.postmark
        XCTAssertEqual(before?.method, "EMAIL")

        XCTAssertTrue(sut.logTouchFromSheet(method: .call, notes: nil, date: Date()))

        // The write happened (I2) and the real postmark is the new touch.
        XCTAssertEqual(sut.postmark?.method, "CALL")
        // The stamp keeps the old one while the sheet closes.
        XCTAssertTrue(sut.hasPendingLanding)
        XCTAssertEqual(sut.shownPostmark, before)

        XCTAssertTrue(sut.startPendingLanding())
        XCTAssertFalse(sut.hasPendingLanding)
        XCTAssertEqual(sut.shownPostmark?.method, "CALL")
    }

    func test_statusLines_waitForTheLanding_butWritesUseTheSavedPerson() {
        let before = sut.person.lastTouchAt
        XCTAssertTrue(sut.logTouchFromSheet(method: .call, notes: nil, date: Date()))

        XCTAssertNotEqual(sut.person.lastTouchAt, before, "the saved person moved on (I1)")
        XCTAssertEqual(sut.shownStatusPerson.lastTouchAt, before, "the status lines wait")

        sut.startPendingLanding()
        XCTAssertEqual(sut.shownStatusPerson.lastTouchAt, sut.person.lastTouchAt)
    }

    func test_sameLookingTouch_stillGetsANewRingIdentity() {
        XCTAssertTrue(sut.logTouchFromSheet(method: .text, notes: nil, date: Date()))
        sut.startPendingLanding()
        let first = sut.shownPostmarkEventID

        XCTAssertTrue(sut.logTouchFromSheet(method: .text, notes: nil, date: Date()))
        XCTAssertEqual(sut.shownPostmarkEventID, first, "held while the sheet closes")
        sut.startPendingLanding()
        XCTAssertNotEqual(sut.shownPostmarkEventID, first, "a second TEXT today still lands")
    }

    func test_failedSheetSave_armsNoLanding() {
        touchRepo.saveError = NSError(domain: "test", code: 1)
        XCTAssertFalse(sut.logTouchFromSheet(method: .call, notes: nil, date: Date()))
        XCTAssertFalse(sut.hasPendingLanding)
        XCTAssertFalse(sut.startPendingLanding(), "a cancelled or failed sheet lands nothing")
        XCTAssertEqual(sut.shownPostmark?.method, "EMAIL")
    }

    func test_quickActionSave_neverLands() {
        XCTAssertNotNil(sut.saveNewTouch(method: .text, notes: nil, date: Date()))
        XCTAssertFalse(sut.hasPendingLanding)
        XCTAssertEqual(sut.shownPostmark?.method, "TEXT", "the postmark is simply in place (I4)")
    }

    func test_firstEverLog_landsFromNoPostmark() {
        touchRepo.events = []
        sut.load()
        XCTAssertNil(sut.shownPostmark)
        XCTAssertTrue(sut.logTouchFromSheet(method: .irl, notes: nil, date: Date()))
        XCTAssertNil(sut.shownPostmark)
        XCTAssertTrue(sut.startPendingLanding())
        XCTAssertNotNil(sut.shownPostmark)
    }

    // MARK: - P39 trigger rules

    func test_errorHaptic_firesOnlyForErrorToasts() {
        XCTAssertTrue(Toast.firesErrorHaptic(Toast(kind: .error, message: "Couldn't save")))
        XCTAssertFalse(Toast.firesErrorHaptic(Toast(kind: .success, message: "Logged")))
        XCTAssertFalse(Toast.firesErrorHaptic(nil), "a toast closing is silent")
    }

    func test_importSuccessHaptic_onlyWhenSomethingWasImported() {
        XCTAssertFalse(ImportResult(importedPeople: [], totalPeople: 0, cadencesCreated: 0, groupsCreated: 0).importedAnything)
        XCTAssertTrue(ImportResult(importedPeople: [], totalPeople: 2, cadencesCreated: 0, groupsCreated: 0).importedAnything)
        XCTAssertTrue(ImportResult(importedPeople: [], totalPeople: 0, cadencesCreated: 0, groupsCreated: 1).importedAnything)
    }

    func test_selectionHaptic_firesOnlyWhileSelecting() {
        XCTAssertTrue(SelectionCoordinator.firesSelectionHaptic(isSelectMode: true))
        XCTAssertFalse(SelectionCoordinator.firesSelectionHaptic(isSelectMode: false), "leaving select mode clears the set silently")
    }
}
