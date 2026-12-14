//
//  PersonRemovalUseCase.swift
//  KeepInTouch
//
//  Removes a person (and their touch history) right away and returns a
//  snapshot that `restore` writes back. The undo lives in the Home toast, so
//  nothing about the removal depends on the detail view staying on screen
//  (issue #406: swiping the sheet away during the old undo window deleted
//  at once).
//

import Foundation

struct PersonRemovalUseCase {
    /// Everything needed to put a removed person back exactly as they were.
    struct RemovedPerson: Equatable, Sendable {
        let person: Person
        let touchEvents: [TouchEvent]
    }

    let personRepository: PersonRepository
    let touchEventRepository: TouchEventRepository

    /// Deletes the person's touch events (one save) and then the person.
    func remove(_ person: Person) throws -> RemovedPerson {
        let events = touchEventRepository.fetchAll(for: person.id)
        try touchEventRepository.batchDelete(ids: events.map(\.id))
        try personRepository.delete(id: person.id)
        NotificationCenter.default.post(name: .personDidChange, object: person.id)
        return RemovedPerson(person: person, touchEvents: events)
    }

    /// Writes the snapshot back. Both repositories upsert by id.
    func restore(_ removed: RemovedPerson) throws {
        try personRepository.save(removed.person)
        if !removed.touchEvents.isEmpty {
            try touchEventRepository.batchSave(removed.touchEvents)
        }
        NotificationCenter.default.post(name: .personDidChange, object: removed.person.id)
    }
}
