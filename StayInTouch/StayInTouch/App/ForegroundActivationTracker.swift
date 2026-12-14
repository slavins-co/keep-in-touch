//
//  ForegroundActivationTracker.swift
//  KeepInTouch
//

import SwiftUI

/// Decides when a `scenePhase` change should re-arm notifications.
///
/// `UIApplicationDelegate.applicationWillEnterForeground` is not called for
/// scene-based (SwiftUI) apps, so the re-arm lives on `scenePhase == .active`.
/// A foreground cold launch already schedules from `didFinishLaunching`, so its
/// first activation is skipped. A background launch (BGAppRefresh, notification
/// action) also schedules there, but the user's first real open is a fresh
/// foreground and must re-arm. After the first activation, only an activation that follows a trip to
/// `.background` counts (a Control Center pull-down is inactive -> active and
/// does not).
struct ForegroundActivationTracker {
    private var hasActivatedOnce = false
    private var wentToBackground = false

    /// Feed every phase change; returns true when the foreground re-arm should run.
    ///
    /// - Parameter launchScheduledInForeground: whether this process's launch
    ///   scheduling ran while the app was in the foreground.
    mutating func shouldRearm(on phase: ScenePhase, launchScheduledInForeground: Bool = true) -> Bool {
        switch phase {
        case .background:
            wentToBackground = true
            return false
        case .active:
            defer { wentToBackground = false }
            guard hasActivatedOnce else {
                hasActivatedOnce = true
                return !launchScheduledInForeground
            }
            return wentToBackground
        case .inactive:
            return false
        @unknown default:
            return false
        }
    }
}
