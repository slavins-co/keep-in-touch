//
//  GrandfatherRecord.swift
//  KeepInTouch
//
//  A copy of the existing-user Pro decision, kept outside the database so it
//  survives "Reset app data" (#542). The settings row stays the source of
//  truth; this is read only when a new row has no decision yet.
//
//  Holds both answers: a recorded "no" keeps a free user free after a reset.
//  The App Group `EntitlementCache` can't do this job. It doesn't say whether
//  Pro was a purchase, a beta build or an existing user, and a launch with an
//  unreadable database sets it to free.
//

import Foundation

struct GrandfatherRecord {
    private static let key = "pro.isGrandfathered"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Nil until a launch has opened the database and decided.
    var isGrandfathered: Bool? {
        defaults.object(forKey: Self.key) as? Bool
    }

    func save(isGrandfathered: Bool) {
        guard self.isGrandfathered != isGrandfathered else { return }
        defaults.set(isGrandfathered, forKey: Self.key)
    }
}
