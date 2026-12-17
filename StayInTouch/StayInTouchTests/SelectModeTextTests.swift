//
//  SelectModeTextTests.swift
//  KeepInTouchTests
//
//  The select-mode bar and recent-group chip words (P12, #457).
//

import XCTest
@testable import StayInTouch

final class SelectModeTextTests: XCTestCase {

    // MARK: - Commit bar

    func test_commitTitle_nilWithNothingSelected() {
        XCTAssertNil(SelectionActionBar.commitTitle(count: 0, isEditingBatch: false))
        XCTAssertNil(SelectionActionBar.commitTitle(count: 0, isEditingBatch: true))
    }

    func test_commitTitle_countsTheSelection() {
        XCTAssertEqual(SelectionActionBar.commitTitle(count: 1, isEditingBatch: false), "Log a connection (1)")
        XCTAssertEqual(SelectionActionBar.commitTitle(count: 3, isEditingBatch: false), "Log a connection (3)")
    }

    func test_commitTitle_batchEditSavesChanges() {
        XCTAssertEqual(SelectionActionBar.commitTitle(count: 2, isEditingBatch: true), "Save changes (2)")
    }

    func test_emptyPrompt() {
        XCTAssertEqual(SelectionActionBar.emptyPrompt, "Select people to log")
    }

    func test_batchEditSubtitle() {
        XCTAssertEqual(SelectionActionBar.batchEditSubtitle, "Editing last batch")
    }

    func test_commitAccessibilityLabel() {
        XCTAssertEqual(SelectionActionBar.commitAccessibilityLabel(count: 1, isEditingBatch: false), "Log a connection with 1 person")
        XCTAssertEqual(SelectionActionBar.commitAccessibilityLabel(count: 3, isEditingBatch: false), "Log a connection with 3 people")
        XCTAssertEqual(SelectionActionBar.commitAccessibilityLabel(count: 2, isEditingBatch: true), "Save changes with 2 people")
    }

    // MARK: - Recent-group chips

    func test_chipNames_firstNamesUpToThree() {
        XCTAssertEqual(RecentGroupsSection.chipNames(["Kate Bell", "Maximiliana Longname-Fixture", "Mom"]), "Kate, Maximiliana, Mom")
        XCTAssertEqual(RecentGroupsSection.chipNames(["Anna Haro"]), "Anna")
    }

    func test_chipNames_countsTheRest() {
        XCTAssertEqual(RecentGroupsSection.chipNames(["Kate Bell", "Mom", "Anna Haro", "Daniel Higgins Jr.", "Hank M. Zakroff"]), "Kate, Mom, Anna +2")
    }

    func test_chipAccessibilityLabel_fullNames() {
        XCTAssertEqual(RecentGroupsSection.chipAccessibilityLabel(["Kate Bell", "Mom"]), "Select Kate Bell, Mom")
    }
}
