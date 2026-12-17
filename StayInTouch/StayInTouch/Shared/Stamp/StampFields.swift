//
//  StampFields.swift
//  KeepInTouch
//
//  The stamp's eight muted fields (#450, DESIGN.md "Stamp fields", Q3).
//  Keyed by the light hex `Person.avatarColor` already stores, so no data
//  changes. Each field has a dark same-hue initial in light mode and a light
//  one in dark mode; an unknown or malformed value falls back to lilac.
//  Adaptive colors, so no view reads `colorScheme`.
//

import SwiftUI

enum StampFields {

    struct Field: Equatable, Sendable {
        let background: Palette.HexPair
        let initials: Palette.HexPair
    }

    /// Light field / light initials / dark field / dark initials, keyed by
    /// the uppercased six-digit avatar hex. Order matches DESIGN.md's table.
    static let fields: [(key: String, field: Field)] = [
        ("FF6B6B", make("E9C7BE", "602D20", "5B3B33", "EEC4BA")),  // coral 7.1 / 6.3
        ("F38181", make("E9BEC9", "602030", "5B333D", "EEBAC7")),  // rose 7.3 / 6.3
        ("FCBAD3", make("E9BEDC", "60204C", "5B334F", "EEBADE")),  // pink 7.1 / 6.3
        ("AA96DA", make("CBBEE9", "332060", "3F335B", "C9BAEE")),  // lilac 8.0 / 6.4
        ("95E1D3", make("BEDBE9", "204A60", "334E5B", "BADCEE")),  // sky 6.6 / 6.1
        ("4ECDC4", make("BEE9E5", "206059", "335B57", "BAEEE8")),  // teal 5.5 / 5.9
        ("6BCB77", make("BEE9C2", "206025", "335B37", "BAEEBE")),  // green 5.7 / 6.0
        ("FFD93D", make("E9DEBE", "604F20", "5B5133", "EEE0BA")),  // amber 5.9 / 6.0
    ]

    /// Lilac, for an unknown or malformed avatar hex.
    static let fallback = make("CBBEE9", "332060", "3F335B", "C9BAEE")

    /// The field for a stored avatar hex ("#FF6B6B", "ff6b6b", "FFFF6B6B").
    static func field(for avatarHex: String) -> Field {
        let key = normalizedKey(avatarHex)
        return fields.first(where: { $0.key == key })?.field ?? fallback
    }

    /// Uppercased six-digit RGB: strips "#", expands 3-digit, drops an
    /// 8-digit ARGB alpha (as `Color(hex:)` reads it).
    static func normalizedKey(_ hex: String) -> String {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted).uppercased()
        switch cleaned.count {
        case 3: return cleaned.map { "\($0)\($0)" }.joined()
        case 8: return String(cleaned.suffix(6))
        default: return cleaned
        }
    }

    private static func make(_ lightField: String, _ lightInitials: String,
                             _ darkField: String, _ darkInitials: String) -> Field {
        Field(background: Palette.HexPair(light: lightField, dark: darkField),
              initials: Palette.HexPair(light: lightInitials, dark: darkInitials))
    }
}
