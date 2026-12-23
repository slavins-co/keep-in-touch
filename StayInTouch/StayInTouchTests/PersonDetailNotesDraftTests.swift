//
//  PersonDetailNotesDraftTests.swift
//  KeepInTouchTests
//
//  "Notes for next time" used to save only when the field lost focus, so
//  text typed just before the sheet was swiped away was lost (#407). Edits
//  now go to a `NextTouchNotesDraft` that saves after a short debounce, and
//  the card flushes it when it disappears or the app leaves the foreground.
//

import XCTest
@testable import StayInTouch

@MainActor
final class PersonDetailNotesDraftTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var person: Person!
    private var viewModel: PersonDetailViewModel!

    override func setUp() async throws {
        try await super.setUp()
        let cadence = TestFactory.makeCadence()
        person = TestFactory.makePerson(cadenceId: cadence.id)
        personRepo = MockPersonRepository()
        personRepo.people = [person]
    }

    /// Wires the draft to the real view model save path, as the card does.
    private func makeSUT(delay: Duration = .seconds(60)) -> NextTouchNotesDraft {
        let cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: person.cadenceId)]
        let viewModel = PersonDetailViewModel(
            person: person,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: MockGroupRepository(),
            touchRepository: MockTouchEventRepository()
        )
        self.viewModel = viewModel
        return NextTouchNotesDraft(delay: delay) { PersonConversationContextCard.save($0, to: viewModel) }
    }

    func test_draft_isSavedWhenFlushedBeforeDebounce() {
        let sut = makeSUT()
        let savesBefore = personRepo.savedPersons.count

        sut.update("Ask about the trip")
        XCTAssertEqual(personRepo.savedPersons.count, savesBefore, "debounced, not saved yet")

        // Sheet dismissed while the field is still focused.
        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.last?.nextTouchNotes, "Ask about the trip")
        XCTAssertEqual(viewModel.person.nextTouchNotes, "Ask about the trip")
    }

    func test_draft_isSavedAfterDebounce() async throws {
        let sut = makeSUT(delay: .milliseconds(10))

        sut.update("Bring the book back")
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(personRepo.savedPersons.last?.nextTouchNotes, "Bring the book back")
    }

    func test_rapidEdits_saveOnlyLatestText() {
        let sut = makeSUT()
        let savesBefore = personRepo.savedPersons.count

        sut.update("A")
        sut.update("Ab")
        sut.update("Abc")
        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore + 1)
        XCTAssertEqual(personRepo.savedPersons.last?.nextTouchNotes, "Abc")
    }

    func test_flushWithoutDraft_doesNotSave() {
        let sut = makeSUT()
        let savesBefore = personRepo.savedPersons.count

        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore)
    }

    func test_clearingDraft_savesNil() {
        let sut = makeSUT()
        sut.update("Something")
        sut.flush()

        sut.update("")
        sut.flush()

        XCTAssertNil(personRepo.savedPersons.last?.nextTouchNotes)
    }

    func test_unchangedText_doesNotSave() {
        let sut = makeSUT()
        let savesBefore = personRepo.savedPersons.count

        // The card loads the stored (empty) notes into the field on appear.
        sut.update("")
        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore)
    }

    func test_flushAfterDebounceSave_doesNotSaveAgain() async throws {
        let sut = makeSUT(delay: .milliseconds(10))
        sut.update("Once")
        try await Task.sleep(for: .milliseconds(300))
        let savesAfterDebounce = personRepo.savedPersons.count

        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.count, savesAfterDebounce)
    }

    // MARK: - Review fixes (#407)

    func test_openingLongStoredNotes_isNotClampedOrSaved() async throws {
        let long = String(repeating: "x", count: 600)
        person.nextTouchNotes = long
        personRepo.people = [person]
        let sut = makeSUT(delay: .milliseconds(10))
        let savesBefore = personRepo.savedPersons.count

        // The card loads the stored text; the field's onChange reports it.
        let shown = PersonConversationContextCard.normalizedEdit(long, previous: "", loaded: long)
        XCTAssertEqual(shown, long, "stored text is never truncated on open")
        sut.update(shown)
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore, "no save without an edit")
        XCTAssertEqual(viewModel.person.nextTouchNotes, long)
    }

    func test_typedTextOverLimit_isClamped() {
        let typed = String(repeating: "y", count: 501)
        let shown = PersonConversationContextCard.normalizedEdit(typed, previous: "yyy", loaded: "yyy")
        XCTAssertEqual(shown.count, PersonConversationContextCard.maxLength)
    }

    func test_oneKeystrokeInLongStoredNote_keepsTheStoredText() {
        let long = String(repeating: "x", count: 600)

        let appended = PersonConversationContextCard.normalizedEdit(long + "z", previous: long, loaded: long)
        let inserted = PersonConversationContextCard.normalizedEdit("z" + long, previous: long, loaded: long)

        XCTAssertEqual(appended, long)
        XCTAssertEqual(inserted, long, "typing at the start must not push the tail off")
    }

    func test_longStoredNote_canStillBeShortenedAndEdited() {
        let long = String(repeating: "x", count: 600)
        let shorter = String(long.dropLast(10))

        XCTAssertEqual(
            PersonConversationContextCard.normalizedEdit(shorter, previous: long, loaded: long), shorter
        )
        XCTAssertEqual(
            PersonConversationContextCard.normalizedEdit(shorter + "y", previous: shorter, loaded: long),
            shorter + "y",
            "edits up to the stored length are allowed"
        )
    }

    func test_pasteInsideNearlyFullNote_doesNotDropItsEnding() {
        let note = String(repeating: "a", count: 494) + "END"
        let pasted = String(repeating: "b", count: 50) + note

        XCTAssertEqual(
            PersonConversationContextCard.normalizedEdit(pasted, previous: note, loaded: note), note
        )
    }

    func test_notesSave_keepsATouchLoggedOutsideTheOpenDetail() {
        let sut = makeSUT()
        var logged = person!
        logged.lastTouchAt = Date(timeIntervalSince1970: 1_800_000_000)
        personRepo.people = [logged]

        sut.update("Typed after Siri logged a call")
        sut.flush()

        XCTAssertEqual(personRepo.savedPersons.last?.lastTouchAt, logged.lastTouchAt)
    }

    func test_pendingDraft_isNotSavedAfterPersonRemoved() {
        let sut = makeSUT()
        sut.update("Typed just before removing")
        let savesBefore = personRepo.savedPersons.count

        XCTAssertNotNil(viewModel.removePerson())
        sut.flush() // the card's onDisappear

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore, "deleted person must not be re-saved")
        XCTAssertNil(personRepo.fetch(id: person.id))
    }

    /// "Erase all data" can land while the sheet is open (#536).
    func test_pendingDraft_isNotSavedAfterErase() {
        let sut = makeSUT()
        sut.update("Typed while the erase waited")
        let savesBefore = personRepo.savedPersons.count

        personRepo.people = []
        NotificationCenter.default.post(name: .dataDidErase, object: nil)
        sut.flush() // the card's onDisappear

        XCTAssertEqual(personRepo.savedPersons.count, savesBefore, "erased person must not be re-saved")
        XCTAssertNil(personRepo.fetch(id: person.id))
    }

    func test_notesSave_postsNoListReloadUntilNotifyCalled() {
        let sut = makeSUT()
        final class Counter: @unchecked Sendable { var n = 0 }
        let counter = Counter()
        let token = NotificationCenter.default.addObserver(
            forName: .personDidChange, object: nil, queue: nil
        ) { _ in counter.n += 1 }
        defer { NotificationCenter.default.removeObserver(token) }

        sut.update("Typing")
        sut.flush()
        XCTAssertEqual(counter.n, 0)

        viewModel.notifyPersonChanged()
        viewModel.notifyPersonChanged()
        XCTAssertEqual(counter.n, 1, "nothing new to announce the second time")
    }
}
