//
//  PersonRemovalUseCase.swift
//  KeepInTouch
//
//  Removes a person (and their touch history) right away and returns a
//  snapshot that `restore` writes back. The undo lives in the Home toast, so
//  nothing about the removal depends on the detail view staying on screen
//  (issue #406: swiping the sheet away during the old undo window deleted
//  at once). Removal and restore each go through one `PersonRemovalStore`
//  write, and Undo reuses the store the removal used.
//

import Foundation

struct PersonRemovalUseCase: Sendable {
    /// Everything needed to put a removed person back exactly as they were.
    struct RemovedPerson: Equatable, Sendable {
        let person: Person
        let touchEvents: [TouchEvent]
    }

    let store: PersonRemovalStore

    func remove(_ person: Person) throws -> RemovedPerson {
        let removed = try store.remove(person)
        NotificationCenter.default.post(name: .personDidChange, object: person.id)
        return removed
    }

    func restore(_ removed: RemovedPerson) throws {
        try store.restore(removed)
        NotificationCenter.default.post(name: .personDidChange, object: removed.person.id)
    }
}
