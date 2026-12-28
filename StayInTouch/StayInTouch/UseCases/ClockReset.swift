//
//  ClockReset.swift
//  KeepInTouch
//

import Foundation

extension Person {
    /// "Start fresh" on Home and "Reset last contact dates" in Settings (I19):
    /// in touch as of now. A reminder date of today or earlier would still
    /// make them past due, so it goes; a later one is a plan and stays (#576).
    func resettingClock(at now: Date, calendar: Calendar = .current) -> Person {
        var reset = self
        reset.lastTouchAt = now
        reset.modifiedAt = now
        if let customDueDate, calendar.startOfDay(for: customDueDate) <= calendar.startOfDay(for: now) {
            reset.customDueDate = nil
        }
        return reset
    }
}
