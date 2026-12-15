//
//  ForegroundActivationTrackerTests.swift
//  KeepInTouchTests
//

import SwiftUI
import XCTest
@testable import StayInTouch

final class ForegroundActivationTrackerTests: XCTestCase {
    func testFirstActivationAfterLaunchDoesNotRearm() {
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .inactive))
        XCTAssertFalse(tracker.shouldRearm(on: .active))
    }

    func testColdLaunchThroughBackgroundDoesNotRearmTwice() {
        var tracker = ForegroundActivationTracker()
        // Some launches report background -> inactive -> active.
        XCTAssertFalse(tracker.shouldRearm(on: .background))
        XCTAssertFalse(tracker.shouldRearm(on: .inactive))
        XCTAssertFalse(tracker.shouldRearm(on: .active))
    }

    func testReturnFromBackgroundRearmsOncePerForeground() {
        var tracker = ForegroundActivationTracker()
        _ = tracker.shouldRearm(on: .active)

        XCTAssertFalse(tracker.shouldRearm(on: .inactive))
        XCTAssertFalse(tracker.shouldRearm(on: .background))
        XCTAssertFalse(tracker.shouldRearm(on: .inactive))
        XCTAssertTrue(tracker.shouldRearm(on: .active))
        // A repeated .active without a trip to the background is not a new foreground.
        XCTAssertFalse(tracker.shouldRearm(on: .active))
    }

    func testBriefInactiveBlipDoesNotRearm() {
        var tracker = ForegroundActivationTracker()
        _ = tracker.shouldRearm(on: .active)

        // Control Center / notification shade: inactive and back, never backgrounded.
        XCTAssertFalse(tracker.shouldRearm(on: .inactive))
        XCTAssertFalse(tracker.shouldRearm(on: .active))
    }

    func testEachSubsequentForegroundRearms() {
        var tracker = ForegroundActivationTracker()
        _ = tracker.shouldRearm(on: .active)
        var count = 0
        for _ in 0..<3 {
            _ = tracker.shouldRearm(on: .background)
            if tracker.shouldRearm(on: .active) { count += 1 }
        }
        XCTAssertEqual(count, 3)
    }

    func testFirstActivationLongAfterLaunchScheduleRearms() {
        // A background launch: the app is first opened well after it scheduled.
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .inactive, sinceLaunchSchedule: 3_600))
        XCTAssertTrue(tracker.shouldRearm(on: .active, sinceLaunchSchedule: 3_600))
        // Only the first activation is judged by the launch schedule.
        XCTAssertFalse(tracker.shouldRearm(on: .active, sinceLaunchSchedule: 3_600))
    }

    func testSlowColdLaunchStillSkipsFirstActivation() {
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .active, sinceLaunchSchedule: 30))
    }

    func testInitialActivePhaseThenReturnRearms() {
        // With `initial: true` an already-active launch is seen as the first activation.
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .active))
        _ = tracker.shouldRearm(on: .background)
        XCTAssertTrue(tracker.shouldRearm(on: .active))
    }
}
