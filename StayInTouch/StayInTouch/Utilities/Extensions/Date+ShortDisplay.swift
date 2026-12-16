//
//  Date+ShortDisplay.swift
//  KeepInTouch
//
//  Dates read "Jan 13", with the year only when it isn't the reference
//  year (DESIGN.md Voice, P3).
//

import Foundation

extension Date {
    /// "Jan 13", or "Jan 13, 2025" when the year differs from `referenceDate`'s.
    nonisolated func shortDisplay(relativeTo referenceDate: Date = Date(), calendar: Calendar = .current) -> String {
        let style = Date.FormatStyle().month(.abbreviated).day()
        if calendar.component(.year, from: self) == calendar.component(.year, from: referenceDate) {
            return formatted(style)
        }
        return formatted(style.year())
    }
}
