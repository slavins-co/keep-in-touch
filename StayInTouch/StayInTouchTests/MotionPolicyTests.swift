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

    // #444 (B10): sites that keep their own timing still honor Reduce Motion.

    func test_baseAnimation_isKeptWhenReduceMotionOff() {
        let base = Animation.easeInOut(duration: 0.3)
        XCTAssertEqual(MotionPolicy.animation(base, reduceMotion: false), base)
        XCTAssertEqual(MotionPolicy.animation(base, reduceMotion: false, fadeWhenReduced: true), base)
    }

    func test_baseAnimation_isNilWhenReduceMotionOn() {
        XCTAssertNil(MotionPolicy.animation(.easeInOut(duration: 0.35), reduceMotion: true))
    }

    func test_baseAnimation_fadesWhenReduceMotionOnAndFadeRequested() {
        XCTAssertEqual(
            MotionPolicy.animation(.easeInOut(duration: 0.3), reduceMotion: true, fadeWhenReduced: true),
            .easeOut(duration: MotionPolicy.duration)
        )
    }

    func test_edgeMove_isOpacityOnlyWhenReduceMotionOn() {
        XCTAssertTrue(MotionPolicy.movesEdge(reduceMotion: false))
        XCTAssertFalse(MotionPolicy.movesEdge(reduceMotion: true))
    }

    @MainActor
    func test_withMotion_returnsBodyResult() {
        XCTAssertEqual(MotionPolicy.withMotion(reduceMotion: true) { 7 }, 7)
        XCTAssertEqual(MotionPolicy.withMotion(reduceMotion: false) { 8 }, 8)
    }
}
