//
//  NameOrder.swift
//  KeepInTouch
//

import Foundation

/// The one order every A-Z contact list uses (#591): the Contacts tab, the
/// "Add from Contacts" picker, and setup's picker and the steps after it.
enum NameOrder {
    /// The section a name belongs to: its first letter without accents, so
    /// "Élodie" is under E, or "#" when it doesn't start with a letter.
    /// Letters that aren't an accented form of another (Ø, Ł) keep their own.
    static func sectionLetter(for name: String) -> String {
        let first = name.prefix(1)
            .folding(options: .diacriticInsensitive, locale: .current)
            .uppercased()
        return first.rangeOfCharacter(from: .letters) != nil ? first : "#"
    }

    /// A-Z, with "#" last. Different letters can compare as the same (あ and
    /// ア); those go by character code, so sections never swap places.
    static func sectionPrecedes(_ lhs: String, _ rhs: String) -> Bool {
        if (lhs == "#") != (rhs == "#") { return rhs == "#" }
        let order = lhs.localizedCaseInsensitiveCompare(rhs)
        return order == .orderedSame ? lhs < rhs : order == .orderedAscending
    }

    static func namePrecedes(_ lhs: String, _ rhs: String) -> Bool {
        lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
    }
}
