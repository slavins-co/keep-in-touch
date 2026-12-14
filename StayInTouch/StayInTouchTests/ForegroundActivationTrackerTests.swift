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

    func testFirstActivationAfterBackgroundLaunchRearms() {
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .inactive, launchScheduledInForeground: false))
        XCTAssertTrue(tracker.shouldRearm(on: .active, launchScheduledInForeground: false))
        // Only the first activation is special.
        XCTAssertFalse(tracker.shouldRearm(on: .active, launchScheduledInForeground: false))
    }

    func testForegroundLaunchStillSkipsFirstActivationWhenFlagTrue() {
        var tracker = ForegroundActivationTracker()
        XCTAssertFalse(tracker.shouldRearm(on: .active, launchScheduledInForeground: true))
    }
}
