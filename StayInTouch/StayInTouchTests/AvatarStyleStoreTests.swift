//
//  AvatarStyleStoreTests.swift
//  StayInTouchTests
//
//  Avatar style setting: model and App Group store (#518).
//

import XCTest
@testable import StayInTouch

final class AvatarStyleStoreTests: XCTestCase {

    private var suiteName = ""
    private var defaults = UserDefaults.standard

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "AvatarStyleStoreTests-\(UUID())"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testUnsetStoreReadsStamp() {
        XCTAssertEqual(AvatarStyleStore(defaults: defaults).style, .stamp)
    }

    func testRoundTripIncludingFreshStoreOnSameDefaults() {
        let store = AvatarStyleStore(defaults: defaults)
        store.style = .circle
        XCTAssertEqual(store.style, .circle)
        XCTAssertEqual(AvatarStyleStore(defaults: defaults).style, .circle)
    }

    func testUnknownRawValueReadsStamp() {
        defaults.set("hexagon", forKey: "avatarStyle")
        XCTAssertEqual(AvatarStyleStore(defaults: defaults).style, .stamp)
    }

    func testAllCasesOrder() {
        XCTAssertEqual(AvatarStyle.allCases, [.stamp, .circle])
    }

    func testDisplayNames() {
        XCTAssertEqual(AvatarStyle.stamp.displayName, "Stamps")
        XCTAssertEqual(AvatarStyle.circle.displayName, "Circles")
    }
}
