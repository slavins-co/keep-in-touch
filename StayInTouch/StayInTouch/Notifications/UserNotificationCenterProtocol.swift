//
//  UserNotificationCenterProtocol.swift
//  KeepInTouch
//

import UserNotifications

// Sendable so concrete implementations can be captured by Swift concurrency
// constructs (TaskGroup, async let). `UNUserNotificationCenter` is documented
// thread-safe; `MockUserNotificationCenter` is `@unchecked Sendable` with an
// internal lock guarding all mutable state.
//
// The async requirements are `@concurrent` (#516). Under approachable
// concurrency they would default to `nonisolated(nonsending)`, so a
// `@MainActor` caller skips its hop back after `await`. The witnesses are
// Objective-C completion-handler imports that finish on a background queue,
// which left `NotificationScheduler` running off the main actor until it
// trapped. `@concurrent` makes every caller hop back to its own executor.
protocol UserNotificationCenterProtocol: Sendable {
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
    @concurrent func add(_ request: UNNotificationRequest) async throws
    @concurrent func setBadgeCount(_ newBadgeCount: Int) async throws
    func removeAllPendingNotificationRequests()
    /// Clears what is already in Notification Center.
    func removeAllDeliveredNotifications()
    /// Current system authorization status (what iOS Settings says right now).
    @concurrent func authorizationStatus() async -> UNAuthorizationStatus
    /// Shows the system permission prompt when status is `.notDetermined`;
    /// otherwise returns the existing decision without prompting.
    @concurrent func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
}

extension UNUserNotificationCenter: UserNotificationCenterProtocol {
    @concurrent func authorizationStatus() async -> UNAuthorizationStatus {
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
