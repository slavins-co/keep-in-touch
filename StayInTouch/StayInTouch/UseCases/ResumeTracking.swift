//
//  ResumeTracking.swift
//  KeepInTouch
//

import Foundation

/// Resume, from a person's page or from Settings > Paused (I12). Both screens
/// ask "When did you last connect?" and must record the same answer (#577).
enum ResumeTracking {
    /// The person with tracking back on, and the connection to save with them.
    /// `lastTouchAt` is nil for Skip, which records nothing. The answer sets
    /// the last touch even when it is older. One at least as recent also ends
    /// the snooze and reminder date, as any newer log does (I1).
    static func resumed(
        _ person: Person, lastTouchAt: Date?, now: Date = Date()
    ) -> (person: Person, touch: TouchEvent?) {
        var resumed = person
        resumed.isPaused = false
        resumed.modifiedAt = now
        guard let lastTouchAt else { return (resumed, nil) }

        // The pickers stop at today. A later date would keep real connections
        // from counting until it passed (#578).
        let date = min(lastTouchAt, now)
        let touch = TouchEvent(
            id: UUID(),
            personId: person.id,
            at: date,
            method: .other,
            notes: "Resumed tracking",
            timeOfDay: nil,
            createdAt: now,
            modifiedAt: now
        )
        resumed.lastTouchAt = date
        resumed.lastTouchMethod = touch.method
        resumed.lastTouchNotes = touch.notes
        if date >= person.lastTouchAt ?? .distantPast {
            resumed.snoozedUntil = nil
            resumed.customDueDate = nil
        }
        return (resumed, touch)
    }
}
