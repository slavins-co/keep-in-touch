//
//  TutorialDemoDataTests.swift
//  StayInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
final class TutorialDemoDataTests: XCTestCase {
    /// The tour points at Message, Call and Email, so its sample person needs
    /// a number and an address or all three are off (#592).
    func testSamplePersonHasEveryQuickAction() {
        let data = TutorialDemoData.previewData
        XCTAssertNil(PersonQuickActionsBar.unavailableReason(
            hasPhone: data.phone != nil, hasEmail: data.email != nil, contactUnavailable: false
        ))
    }
}
