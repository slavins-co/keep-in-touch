//
//  UserNotificationCenterProtocol.swift
//  KeepInTouch
//

import UserNotifications

// Sendable so concrete implementations can be captured by Swift concurrency
// constructs (TaskGroup, async let). `UNUserNotificationCenter` is documented
// thread-safe; `MockUserNotificationCenter` is `@unchecked Sendable` with an
// internal lock guarding all mutable state.
protocol UserNotificationCenterProtocol: Sendable {
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
    func add(_ request: UNNotificationRequest) async throws
    func setBadgeCount(_ newBadgeCount: Int) async throws
    func removeAllPendingNotificationRequests()
    /// Current system authorization status (what iOS Settings says right now).
    func authorizationStatus() async -> UNAuthorizationStatus
    /// Shows the system permission prompt when status is `.notDetermined`;
    /// otherwise returns the existing decision without prompting.
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
}

extension UNUserNotificationCenter: UserNotificationCenterProtocol {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }
}

extension UNAuthorizationStatus {
    /// True when iOS will deliver notifications (full, provisional or ephemeral).
    var allowsDelivery: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral: true
        case .notDetermined, .denied: false
        @unknown default: false
        }
    }
}
