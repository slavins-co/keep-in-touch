//
//  ToastAccessibilityTests.swift
//  StayInTouchTests
//
//  #443 (B8): toasts reach VoiceOver, and the error toast stays up long
//  enough to be heard.
//

import XCTest
@testable import StayInTouch

@MainActor
final class ToastAccessibilityTests: XCTestCase {
    func test_successToast_announcesMessage() {
        let manager = SuccessToastManager()
        var announced: [String] = []
        manager.announce = { announced.append($0) }

        manager.show("Logged with Kate")

        XCTAssertEqual(announced, ["Logged with Kate"])
    }

    func test_successToast_announcesActionTitleWithMessage() {
        let manager = SuccessToastManager()
        var announced: [String] = []
        manager.announce = { announced.append($0) }

        manager.show("Logged 3 people", actionTitle: "Forgot someone?")

        XCTAssertEqual(announced, ["Logged 3 people. Forgot someone?"])
    }

    func test_errorToast_announcesMessage() {
        let manager = ErrorToastManager()
        var announced: [String] = []
        manager.announce = { announced.append($0) }

        manager.show(.saveFailed("test"))

        XCTAssertEqual(announced, ["Couldn't save changes. Please try again."])
    }

    func test_errorToastDuration_extendsUnderVoiceOver() {
        XCTAssertEqual(ErrorToastManager.displayDuration(voiceOverRunning: false), DS.Timing.errorToastSeconds)
        XCTAssertEqual(ErrorToastManager.displayDuration(voiceOverRunning: true), 10)
    }
}
