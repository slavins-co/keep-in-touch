//
//  SelectionCoordinatorTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
final class SelectionCoordinatorTests: XCTestCase {

    func testInitialStateIsIdle() {
        let sut = SelectionCoordinator()
        XCTAssertFalse(sut.isSelectMode)
        XCTAssertTrue(sut.selection.isEmpty)
        XCTAssertFalse(sut.hasSelection)
        XCTAssertEqual(sut.count, 0)
    }

    func testEnterWithoutPreselectIsEmpty() {
        let sut = SelectionCoordinator()
        sut.enter(origin: .home)
        XCTAssertTrue(sut.isSelectMode)
        XCTAssertEqual(sut.origin, .home)
        XCTAssertTrue(sut.selection.isEmpty)
    }

    func testEnterWithPreselectAddsThatPerson() {
        let sut = SelectionCoordinator()
        let id = UUID()
        sut.enter(origin: .people, preselect: id)
        XCTAssertTrue(sut.isSelectMode)
        XCTAssertEqual(sut.origin, .people)
        XCTAssertEqual(sut.selection, [id])
    }

    func testToggleAddsAndRemoves() {
        let sut = SelectionCoordinator()
        let a = UUID()
        sut.enter(origin: .home)
        sut.toggle(a)
        XCTAssertTrue(sut.contains(a))
        sut.toggle(a)
        XCTAssertFalse(sut.contains(a))
    }

    func testSetSelectionReplacesEntire() {
        let sut = SelectionCoordinator()
        let a = UUID(), b = UUID(), c = UUID()
        sut.enter(origin: .home, preselect: a)
        sut.setSelection([b, c])
        XCTAssertFalse(sut.contains(a))
        XCTAssertTrue(sut.contains(b))
        XCTAssertTrue(sut.contains(c))
        XCTAssertEqual(sut.count, 2)
    }

    func testRemoveTakesOutOneSelection() {
        let sut = SelectionCoordinator()
        let a = UUID(), b = UUID()
        sut.enter(origin: .home)
        sut.toggle(a)
        sut.toggle(b)
        sut.remove(a)
        XCTAssertEqual(sut.selection, [b])
    }

    func testExitClearsModeAndSelection() {
        let sut = SelectionCoordinator()
        sut.enter(origin: .home, preselect: UUID())
        sut.toggle(UUID())
        sut.exit()
        XCTAssertFalse(sut.isSelectMode)
        XCTAssertTrue(sut.selection.isEmpty)
    }
    // MARK: - Batch edit ("Forgot someone?", I7)

    private func makeContext(_ personIds: [UUID]) -> BatchEditContext {
        let events = personIds.map { TestFactory.makeTouchEvent(personId: $0, method: .call) }
        return BatchEditContext.make(from: events, method: .call, notes: "Dinner", date: Date(), timeOfDay: .evening)!
    }

    func testMakeContextIsNilWhenNothingWasWritten() {
        XCTAssertNil(BatchEditContext.make(from: [], method: .text, notes: nil, date: Date(), timeOfDay: nil))
    }

    func testMakeContextKeysEventsByPersonAndKeepsFormValues() {
        let a = UUID(), b = UUID()
        let ctx = makeContext([a, b])
        XCTAssertEqual(Set(ctx.priorPersonIds), [a, b])
        XCTAssertEqual(ctx.priorEventIds.count, 2)
        XCTAssertEqual(ctx.method, .call)
        XCTAssertEqual(ctx.notes, "Dinner")
        XCTAssertEqual(ctx.timeOfDay, .evening)
    }

    func testEnterBatchEditPreselectsPriorPeopleAndKeepsOrigin() {
        let sut = SelectionCoordinator()
        let a = UUID(), b = UUID()
        sut.enter(origin: .people)
        sut.exit()
        sut.enterBatchEdit(makeContext([a, b]))
        XCTAssertTrue(sut.isSelectMode)
        XCTAssertTrue(sut.isEditingBatch)
        XCTAssertEqual(sut.selection, [a, b])
        XCTAssertEqual(sut.origin, .people)
    }

    func testDoneExitDropsBatchEdit() {
        let sut = SelectionCoordinator()
        sut.enterBatchEdit(makeContext([UUID()]))
        // Done in either tab's toolbar and the post-commit cleanup both call exit().
        sut.exit()
        XCTAssertFalse(sut.isSelectMode)
        XCTAssertFalse(sut.isEditingBatch)
        XCTAssertNil(sut.batchEdit)
        XCTAssertTrue(sut.selection.isEmpty)
    }

    func testDeselectingEveryoneKeepsBatchEditUntilExit() {
        let sut = SelectionCoordinator()
        let a = UUID()
        sut.enterBatchEdit(makeContext([a]))
        sut.toggle(a)
        XCTAssertFalse(sut.hasSelection)
        XCTAssertTrue(sut.isEditingBatch)
    }

    func testPlainEnterAfterExitIsNotABatchEdit() {
        let sut = SelectionCoordinator()
        sut.enterBatchEdit(makeContext([UUID()]))
        sut.exit()
        sut.enter(origin: .home)
        XCTAssertFalse(sut.isEditingBatch)
        XCTAssertTrue(sut.selection.isEmpty)
    }
}
