//
//  LogSheetCopyTests.swift
//  StayInTouchTests
//
//  The log sheets' notes count and bulk sheet titles (#459, #460; P14, P15).
//

import XCTest
@testable import StayInTouch

final class LogSheetCopyTests: XCTestCase {

    // MARK: - Notes remaining count (P14)

    func testNotesLimit_isFiveHundred() {
        XCTAssertEqual(TouchNotes.characterLimit, 500)
    }

    func testRemainingLabel_hiddenBelowFourHundredFifty() {
        XCTAssertNil(TouchNotes.remainingLabel(forCount: 0))
        XCTAssertNil(TouchNotes.remainingLabel(forCount: 449))
    }

    func testRemainingLabel_showsFromFourHundredFifty() {
        XCTAssertEqual(TouchNotes.remainingLabel(forCount: 450), "50 left")
        XCTAssertEqual(TouchNotes.remainingLabel(forCount: 499), "1 left")
        XCTAssertEqual(TouchNotes.remainingLabel(forCount: 500), "0 left")
    }

    // MARK: - Bulk sheet (P15)

    func testBulkTitle_newBatchAndBatchEdit() {
        XCTAssertEqual(BulkLogCopy.title(isBatchEdit: false), "Log a connection")
        XCTAssertEqual(BulkLogCopy.title(isBatchEdit: true), "Edit this catch-up")
    }

    func testBulkConfirm_newBatchAndBatchEdit() {
        XCTAssertEqual(BulkLogCopy.confirmTitle(isBatchEdit: false), "Done")
        XCTAssertEqual(BulkLogCopy.confirmTitle(isBatchEdit: true), "Save changes")
    }

    func testBulkPeopleLabel_singularAndPlural() {
        XCTAssertEqual(BulkLogCopy.peopleLabel(count: 1), "1 person")
        XCTAssertEqual(BulkLogCopy.peopleLabel(count: 3), "3 people")
        XCTAssertEqual(BulkLogCopy.peopleLabel(count: 0), "0 people")
    }
}
