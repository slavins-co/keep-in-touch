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

struct PostmarkContent: Hashable, Sendable {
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
        guard let newest = newestEvent(in: events) else { return nil }
        return PostmarkContent(
            method: newest.method.displayName.uppercased(with: locale),
            date: dateText(newest.at, now: now, calendar: calendar, locale: locale).uppercased(with: locale)
        )
    }

    /// The touch the postmark records. Its id gives each landing its own
    /// ring (P37): two touches can read the same, "TEXT / DEC 17".
    static func newestEvent(in events: [TouchEvent]) -> TouchEvent? {
        events.max { lhs, rhs in
            lhs.at == rhs.at ? lhs.createdAt < rhs.createdAt : lhs.at < rhs.at
        }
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
