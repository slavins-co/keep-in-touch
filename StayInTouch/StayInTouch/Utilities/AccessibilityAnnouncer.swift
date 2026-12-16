//
//  AccessibilityAnnouncer.swift
//  KeepInTouch
//
//  Speaks a short status change to VoiceOver (#443, B8). Views that appear
//  without focus, such as toasts and the paywall's status line, are otherwise
//  silent.
//

import Accessibility

enum AccessibilityAnnouncer {
    @MainActor
    static func post(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}
