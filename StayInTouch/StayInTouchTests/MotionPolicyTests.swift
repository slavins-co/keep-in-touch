//
//  MotionPolicyTests.swift
//  StayInTouchTests
//

import XCTest
import SwiftUI
@testable import StayInTouch

final class MotionPolicyTests: XCTestCase {
    func test_animation_isNilWhenReduceMotionOn() {
        XCTAssertNil(MotionPolicy.animation(reduceMotion: true))
    }

    func test_animation_isEaseOutWhenReduceMotionOff() {
        XCTAssertEqual(MotionPolicy.animation(reduceMotion: false), .easeOut(duration: MotionPolicy.duration))
    }

    @MainActor
    func test_withMotion_returnsBodyResult() {
        XCTAssertEqual(MotionPolicy.withMotion(reduceMotion: true) { 7 }, 7)
        XCTAssertEqual(MotionPolicy.withMotion(reduceMotion: false) { 8 }, 8)
    }
}
