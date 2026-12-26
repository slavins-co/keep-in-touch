//
//  PersonRepository.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Foundation

protocol PersonRepository: Sendable {
    func fetch(id: UUID) -> Person?
    func fetchAll() -> [Person]
    func fetchTracked(includePaused: Bool) -> [Person]
    func fetchByCadence(id: UUID, includePaused: Bool) -> [Person]
    func fetchByGroup(id: UUID, includePaused: Bool) -> [Person]
    func searchByName(_ query: String, includePaused: Bool) -> [Person]
    func save(_ person: Person) throws
    func batchSave(_ persons: [Person]) throws
    func delete(id: UUID) throws

    /// Returns the number of currently-paused tracked people without
    /// faulting the matching rows into memory. Backed by Core Data's
    /// `count(for:)` (audit E9, #317) — orders of magnitude cheaper than
    /// fetching every tracked person and filtering in Swift just to read
    /// a display count.
    func pausedCount() -> Int

    /// Returns the number of tracked people whose snooze is still active
    /// (`snoozedUntil > referenceDate`). Takes a reference date because
    /// "active vs expired" depends on now, unlike `pausedCount()`. Backed
    /// by `count(for:)` — no row materialization.
    func snoozedCount(referenceDate: Date) -> Int

    /// Returns the number of tracked, non-demo people — the count the free-tier
    /// contact cap is measured against (#351). Paused people are included (a
    /// paused contact still occupies a tracked slot). Backed by `count(for:)` —
    /// no row materialization.
    func trackedCount() -> Int
}

extension PersonRepository {
    /// The stored version of a person a screen loaded earlier. `save` writes
    /// the whole person, so every edit starts here: a reminder, Siri or
    /// Shortcuts may have logged a connection since the screen loaded, and
    /// saving the screen's copy would write the old last touch back (#538).
    func latest(_ person: Person) -> Person {
        fetch(id: person.id) ?? person
    }

    /// Whoever else already has this Contacts card. One card is one person
    /// (I15), so linking by hand checks here first (#572).
    func otherPerson(linkedTo cnIdentifier: String, than id: UUID) -> Person? {
        fetchTracked(includePaused: true).first { $0.cnIdentifier == cnIdentifier && $0.id != id }
    }
}
