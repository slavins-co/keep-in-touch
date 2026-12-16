//
//  AccessibilityAnnouncer.swift
//  KeepInTouch
//
//  Speaks a short status change to VoiceOver (#443, B8). Views that appear
//  without focus, such as toasts and the paywall's status line, are otherwise
//  silent. High priority, because several toasts appear while a sheet is
//  closing, and that screen change would cut off a default announcement.
//

import Accessibility
import Foundation

enum AccessibilityAnnouncer {
    @MainActor
    static func post(_ message: String) {
        var text = AttributedString(message)
        text.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(text).post()
    }
}
