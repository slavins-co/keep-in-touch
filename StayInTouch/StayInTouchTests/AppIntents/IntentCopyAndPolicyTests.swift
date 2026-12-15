//
//  IntentCopyAndPolicyTests.swift
//  KeepInTouchTests
//
//  Spoken-dialog article grammar and the lock-screen authentication policy
//  on the intents that read or change people (#384).
//

import AppIntents
import XCTest
@testable import StayInTouch

final class IntentCopyAndPolicyTests: XCTestCase {

    func testLoggedPhrase_usesCorrectArticle() {
        XCTAssertEqual(TouchMethod.email.loggedPhrase, "an email")
        XCTAssertEqual(TouchMethod.text.loggedPhrase, "a text")
        XCTAssertEqual(TouchMethod.call.loggedPhrase, "a call")
    }

    func testLoggedPhrase_otherMethods() {
        XCTAssertEqual(TouchMethod.irl.loggedPhrase, "time in person")
        XCTAssertEqual(TouchMethod.facetime.loggedPhrase, "a FaceTime call")
        XCTAssertEqual(TouchMethod.other.loggedPhrase, "a connection")
    }

    func testPeopleIntentsRequireAuthentication() {
        XCTAssertEqual(LogTouchIntent.authenticationPolicy, .requiresAuthentication)
        XCTAssertEqual(GetOverdueContactsIntent.authenticationPolicy, .requiresAuthentication)
        XCTAssertEqual(GetDueSoonContactsIntent.authenticationPolicy, .requiresAuthentication)
        XCTAssertEqual(OpenPersonIntent.authenticationPolicy, .requiresAuthentication)
    }
}
