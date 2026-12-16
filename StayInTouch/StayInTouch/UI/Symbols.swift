//
//  Symbols.swift
//  KeepInTouch
//
//  Catalog of SF Symbol names used on two or more screens (issue #403, I1).
//  Single-use symbols stay inline in their view. Rules for every symbol:
//  outline variants only (the system adds `.fill` for selection), monochrome
//  rendering in rows and controls, tint with accent only when interactive,
//  `.secondary` for informational glyphs, and the label's text style rather
//  than fixed point sizes.
//

import Foundation

enum Symbols {
    static let people = "person.2"
    static let groups = "person.3"
    static let bell = "bell"
    static let lock = "lock"
    static let gift = "gift"
    static let snoozed = "moon.zzz"
    static let paused = "pause.circle"
    static let message = "message"
    static let phone = "phone"
    static let email = "envelope"
    static let video = "video"
    static let stats = "chart.bar"
    static let filter = "line.3.horizontal.decrease"
    static let birthday = "birthday.cake"
    static let done = "checkmark.circle"
    static let warning = "exclamationmark.triangle"

    /// Every name in the catalog, for tests that check each one is a real symbol.
    static let all: [String] = [
        people, groups, bell, lock, gift, snoozed, paused,
        message, phone, email, video, stats,
        filter, birthday, done, warning
    ]
}
