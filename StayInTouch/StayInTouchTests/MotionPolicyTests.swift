//
//  MotionPolicyTests.swift
//  StayInTouchTests
//

import XCTest
import SwiftUI
@testable import StayInTouch

final class MotionPolicyTests: XCTestCase {
    // MARK: Tokens (#448, design/motion.md)

    func test_tokens_matchMotionSpec() {
        XCTAssertEqual(Motion.quick, .smooth(duration: 0.25))
        XCTAssertEqual(Motion.standard, .smooth(duration: 0.3))
        XCTAssertEqual(Motion.sheet, .smooth(duration: 0.35))
        XCTAssertEqual(Motion.postmark, .spring(duration: 0.3, bounce: 0))
        XCTAssertEqual(Motion.fade, .easeOut(duration: 0.2))
    }

    // MARK: Reduce Motion (#444, rule 10)

    func test_token_isKeptWhenReduceMotionOff() {
        XCTAssertEqual(MotionPolicy.animation(Motion.standard, reduceMotion: false), Motion.standard)
        XCTAssertEqual(MotionPolicy.animation(Motion.quick, reduceMotion: false, fadeWhenReduced: true), Motion.quick)
    }

    func test_token_isNilWhenReduceMotionOn() {
        XCTAssertNil(MotionPolicy.animation(Motion.sheet, reduceMotion: true))
    }

    func test_token_fadesWhenReduceMotionOnAndFadeRequested() {
        XCTAssertEqual(
            MotionPolicy.animation(Motion.standard, reduceMotion: true, fadeWhenReduced: true),
            Motion.fade
        )
    }

    func test_edgeMove_isOpacityOnlyWhenReduceMotionOn() {
        XCTAssertTrue(MotionPolicy.movesEdge(reduceMotion: false))
        XCTAssertFalse(MotionPolicy.movesEdge(reduceMotion: true))
    }

    @MainActor
    func test_withMotion_returnsBodyResult() {
        XCTAssertEqual(MotionPolicy.withMotion(Motion.quick, reduceMotion: true) { 7 }, 7)
        XCTAssertEqual(MotionPolicy.withMotion(Motion.quick, reduceMotion: false) { 8 }, 8)
    }
}
