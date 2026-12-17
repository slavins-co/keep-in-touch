//
//  PostmarkContent.swift
//  KeepInTouch
//
//  What the postmark on person detail says (#454, P5; DESIGN.md
//  Iconography, the postmark): the newest `TouchEvent`'s method over its
//  date. A postmark records a real touch, so it reads the events, never the
//  headline fields: after a fresh start, which writes no event (I19), it
//  keeps the newest real touch (Q1). Days and status still come only from
//  `lastTouchAt` (I27).
//

import Foundation

struct PostmarkContent: Equatable, Sendable {
    /// Uppercased method word: "TEXT", "IN PERSON".
    let method: String
    /// Uppercased date: "NOV 21" this calendar year, "NOV 2025" before it.
    let date: String

    /// The newest event's postmark, or nil when nothing is logged. Events
    /// on the same instant fall back to the later `createdAt`, so the
    /// choice never depends on the order they were fetched in.
    static func newest(
        in events: [TouchEvent],
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> PostmarkContent? {
        let newest = events.max { lhs, rhs in
            lhs.at == rhs.at ? lhs.createdAt < rhs.createdAt : lhs.at < rhs.at
        }
        guard let newest else { return nil }
        return PostmarkContent(
            method: newest.method.displayName.uppercased(with: locale),
            date: dateText(newest.at, now: now, calendar: calendar, locale: locale).uppercased(with: locale)
        )
    }

    /// "Nov 21" for a date in `now`'s calendar year, "Nov 2025" otherwise.
    private static func dateText(_ date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            ? style.month(.abbreviated).day()
            : style.month(.abbreviated).year()
        return date.formatted(style)
    }
}
