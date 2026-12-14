//
//  ForegroundActivationTracker.swift
//  KeepInTouch
//

import SwiftUI

/// Decides when a `scenePhase` change should re-arm notifications.
///
/// `UIApplicationDelegate.applicationWillEnterForeground` is not called for
/// scene-based (SwiftUI) apps, so the re-arm lives on `scenePhase == .active`.
/// Cold launch already schedules from `didFinishLaunching`, so the first
/// activation is skipped; after that, only an activation that follows a trip to
/// `.background` counts (a Control Center pull-down is inactive -> active and
/// does not).
struct ForegroundActivationTracker {
    private var hasActivatedOnce = false
    private var wentToBackground = false

    /// Feed every phase change; returns true when the foreground re-arm should run.
    mutating func shouldRearm(on phase: ScenePhase) -> Bool {
        switch phase {
        case .background:
            wentToBackground = true
            return false
        case .active:
            defer { wentToBackground = false }
            guard hasActivatedOnce else {
                hasActivatedOnce = true
                return false
            }
            return wentToBackground
        case .inactive:
            return false
        @unknown default:
            return false
        }
    }
}
