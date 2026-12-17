//
//  WalkthroughLayoutTests.swift
//  StayInTouchTests
//
//  Where the walkthrough card sits (P32): beside its target from the
//  measured height, inside the safe area, and in the half away from the
//  target at accessibility sizes.
//

import XCTest
@testable import StayInTouch

@MainActor
final class WalkthroughLayoutTests: XCTestCase {
    private let height: CGFloat = 800

    func test_noTarget_centers() {
        let placement = WalkthroughLayout.placement(target: nil, cardHeight: 300, containerHeight: height)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: false), 400)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: true), 400)
    }

    func test_targetHigh_cardGoesBelowItUsingTheMeasuredHeight() {
        let target = CGRect(x: 0, y: 100, width: 300, height: 200)
        let placement = WalkthroughLayout.placement(target: target, cardHeight: 240, containerHeight: height)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: false), 300 + 12 + 120)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: true), 800 - 120 - 8, "Bottom half, away from the target")
    }

    func test_targetLow_cardGoesAboveIt() {
        let target = CGRect(x: 0, y: 600, width: 300, height: 100)
        let placement = WalkthroughLayout.placement(target: target, cardHeight: 200, containerHeight: height)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: false), 600 - 12 - 100)
        XCTAssertEqual(placement.centerY(isAccessibilitySize: true), 100 + 8)
    }

    func test_tallCard_staysInsideTheSafeArea() {
        let target = CGRect(x: 0, y: 50, width: 300, height: 100)
        let placement = WalkthroughLayout.placement(target: target, cardHeight: 600, containerHeight: height)
        let center = placement.centerY(isAccessibilitySize: false)
        XCTAssertLessThanOrEqual(center + 300, height - 8)
    }

    func test_progress_readsStepOfTotal() {
        let position = WalkthroughStepCard.position(of: .homeOverdue)
        XCTAssertEqual(position.index, 2)
        XCTAssertEqual(position.count, WalkthroughCoordinator.stepOrder.count)
    }
}
