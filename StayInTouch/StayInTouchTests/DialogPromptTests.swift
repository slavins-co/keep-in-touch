//
//  DialogPromptTests.swift
//  StayInTouchTests
//
//  #453 (P8, P21): the resume prompt keeps all three outcomes (I12), and the
//  detail prompts confirm with a dialog while a failure stays an alert.
//

import XCTest
@testable import StayInTouch

final class DialogPromptTests: XCTestCase {
    func test_resumePrompt_offersTodayPickADateAndSkip() {
        XCTAssertEqual(ResumeChoice.allCases, [.today, .pickDate, .skip])
        XCTAssertEqual(ResumeChoice.allCases.map(\.title), ["Today", "Pick a date", "Skip"])
        XCTAssertEqual(ResumeChoice.promptTitle, "When did you last connect?")
    }

    func test_detailPrompts_confirmWithADialog_failuresStayAlerts() {
        let touch = TestFactory.makeTouchEvent(personId: UUID(), at: Date())
        XCTAssertTrue(PersonDetailAlert.resumePrompt.isDialog)
        XCTAssertTrue(PersonDetailAlert.deleteConfirm(touch).isDialog)
        XCTAssertTrue(PersonDetailAlert.removeConfirm.isDialog)
        XCTAssertFalse(PersonDetailAlert.removeFailed.isDialog)
    }

    func test_removeConfirm_namesThePerson() {
        XCTAssertEqual(PersonDetailAlert.removeConfirm.title(personName: "Kate Bell"), "Remove Kate Bell?")
        XCTAssertEqual(PersonDetailAlert.resumePrompt.title(personName: "Kate Bell"), "When did you last connect?")
    }
}
