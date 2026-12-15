//
//  TouchMethodDisplayNameTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

final class TouchMethodDisplayNameTests: XCTestCase {
    func test_irl_readsInPerson_andRawValueIsUnchanged() {
        XCTAssertEqual(TouchMethod.irl.displayName, "In person")
        XCTAssertEqual(TouchMethod.irl.rawValue, "IRL")
    }

    func test_otherMethods_useRawValue() {
        for method in TouchMethod.allCases where method != .irl {
            XCTAssertEqual(method.displayName, method.rawValue)
        }
    }
}
