//
//  PersonDetailViewInitialStateTests.swift
//  KeepInTouchTests
//
//  TN3211: with @State as a macro, an init assignment is discarded when the
//  declaration has an inline default. The initial state is therefore computed
//  by a pure helper and assigned in init with no declaration default.
//

import XCTest
@testable import StayInTouch

@MainActor
final class PersonDetailViewInitialStateTests: XCTestCase {

    func test_settingsExpanded_normalModeStartsCollapsed() {
        XCTAssertFalse(PersonDetailView.initialSettingsExpanded(for: .normal))
    }

    func test_settingsExpanded_previewModeStartsExpanded() {
        let cadence = Cadence(
            id: UUID(), name: "Sample", frequencyDays: 30, warningDays: 5,
            colorHex: nil, isDefault: true, sortOrder: 0,
            createdAt: Date(), modifiedAt: Date()
        )
        let data = PersonDetailViewModel.PreviewData(
            cadence: cadence, cadences: [cadence], groups: [], touchEvents: [],
            phone: nil, email: nil, contactBirthday: nil
        )
        XCTAssertTrue(PersonDetailView.initialSettingsExpanded(for: .preview(data)))
    }
}
