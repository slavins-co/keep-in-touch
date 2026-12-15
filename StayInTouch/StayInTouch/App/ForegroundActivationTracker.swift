//
//  ForegroundActivationTracker.swift
//  KeepInTouch
//

import SwiftUI

/// Decides when a `scenePhase` change should re-arm notifications.
///
/// `UIApplicationDelegate.applicationWillEnterForeground` is not called for
/// scene-based (SwiftUI) apps, so the re-arm lives on `scenePhase == .active`.
/// A cold launch already schedules from `didFinishLaunching`, so the first
/// activation is skipped while that schedule is fresh. A background launch
/// (BGAppRefresh, notification action) also schedules there, but the user may
/// open the app hours later, so a first activation after a stale schedule
/// re-arms. After that, only an activation that follows a trip to `.background`
/// counts (a Control Center pull-down is inactive -> active and does not).
struct ForegroundActivationTracker {
    /// How long the launch schedule counts as current.
    static let launchScheduleLifetime: TimeInterval = 60

    private var hasActivatedOnce = false
    private var wentToBackground = false

    /// Feed every phase change, including the initial one; returns true when the
    /// foreground re-arm should run.
    ///
    /// - Parameter sinceLaunchSchedule: seconds since launch scheduling ran.
    mutating func shouldRearm(on phase: ScenePhase, sinceLaunchSchedule: TimeInterval = 0) -> Bool {
        switch phase {
        case .background:
            wentToBackground = true
            return false
        case .active:
            defer { wentToBackground = false }
            guard hasActivatedOnce else {
                hasActivatedOnce = true
                return sinceLaunchSchedule > Self.launchScheduleLifetime
            }
            return wentToBackground
        case .inactive:
            return false
        @unknown default:
            return false
        }
    }
}
