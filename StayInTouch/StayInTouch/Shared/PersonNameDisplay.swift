//
//  PersonNameDisplay.swift
//  KeepInTouch
//
//  Pure name-display rules for the "Show nicknames" setting (#521).
//  Foundation only so Domain, widgets and notifications can all call it.
//

import Foundation

enum PersonNameDisplay {
    /// The nickname when it counts: non-empty after trimming and different
    /// from `displayName` (trimmed, case-insensitive). Same rule as
    /// `Person.displayNickname`.
    static func effectiveNickname(displayName: String, nickname: String?) -> String? {
        guard let raw = nickname?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              raw.caseInsensitiveCompare(displayName.trimmingCharacters(in: .whitespacesAndNewlines)) != .orderedSame
        else { return nil }
        return raw
    }

    /// Full-name slot: the nickname when the setting is on and one counts,
    /// otherwise the display name.
    static func shownName(displayName: String, nickname: String?, showsNicknames: Bool) -> String {
        if showsNicknames, let nick = effectiveNickname(displayName: displayName, nickname: nickname) {
            return nick
        }
        return displayName
    }

    /// Short-name slot (greetings, chips): the nickname when shown, otherwise
    /// the first word of the display name.
    static func shortName(displayName: String, nickname: String?, showsNicknames: Bool) -> String {
        if showsNicknames, let nick = effectiveNickname(displayName: displayName, nickname: nickname) {
            return nick
        }
        let first = displayName.split(whereSeparator: \.isWhitespace).first.map(String.init)
        return first ?? displayName
    }
}
