//
//  UserNotificationCenterIsolationTests.swift
//  KeepInTouchTests
//
//  #516: `UNUserNotificationCenter`'s async methods are Objective-C
//  completion-handler imports that finish on a background queue. Called
//  through `UserNotificationCenterProtocol` from the main actor, the caller
//  must still be on the main thread afterwards, or `NotificationScheduler`
//  carries on off the main actor and traps. The mock can't show this (its
//  Swift async methods always return to the caller), so these use the real
//  center.
//

import XCTest
import UserNotifications
@testable import StayInTouch

@MainActor
final class UserNotificationCenterIsolationTests: XCTestCase {

    private var center: any UserNotificationCenterProtocol {
        UNUserNotificationCenter.current()
    }

    func testAuthorizationStatus_returnsToMainThread() async {
        _ = await center.authorizationStatus()
        XCTAssertTrue(Self.isMainThread(), "authorizationStatus() resumed off the main thread")
    }

    func testSetBadgeCount_returnsToMainThread() async {
        try? await center.setBadgeCount(0)
        XCTAssertTrue(Self.isMainThread(), "setBadgeCount(_:) resumed off the main thread")
    }

    func testAdd_returnsToMainThread() async {
        let request = UNNotificationRequest(
            identifier: "isolation-test-\(UUID().uuidString)",
            content: UNMutableNotificationContent(),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3_600, repeats: false)
        )
        try? await center.add(request)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [request.identifier])
        XCTAssertTrue(Self.isMainThread(), "add(_:) resumed off the main thread")
    }

    /// Synchronous, so it reads the thread the caller is actually on.
    private nonisolated static func isMainThread() -> Bool {
        Thread.isMainThread
    }
}
