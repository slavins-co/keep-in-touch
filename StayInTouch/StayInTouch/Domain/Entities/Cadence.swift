//
//  Cadence.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Foundation

struct Cadence: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var frequencyDays: Int
    var warningDays: Int
    var colorHex: String?
    var isDefault: Bool
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
}

extension Cadence {
    /// Manage-list order: flagged defaults first, then `sortOrder`, then name.
    static func displayOrder(_ lhs: Cadence, _ rhs: Cadence) -> Bool {
        if lhs.isDefault != rhs.isDefault { return lhs.isDefault }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }

    /// The frequency the app treats as the default: the first in display
    /// order. The seeder flags every starter frequency `isDefault`, and that
    /// data stays as it is, so only this one is "Default" (I9, #442). With
    /// none flagged, the first in order stands in, so a default always exists.
    static func effectiveDefault(in cadences: [Cadence]) -> Cadence? {
        cadences.min(by: displayOrder)
    }
}
