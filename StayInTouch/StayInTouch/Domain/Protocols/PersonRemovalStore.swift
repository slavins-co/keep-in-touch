//
//  PersonRemovalStore.swift
//  KeepInTouch
//
//  Removes a person together with their touch history, and puts both back.
//  The Core Data implementation does each direction in one context save, so a
//  failure cannot leave a person without history (#406 review).
//

import Foundation

/// Everything needed to put a removed person back exactly as they were.
struct RemovedPerson: Equatable, Sendable {
    let person: Person
    let touchEvents: [TouchEvent]
}

protocol PersonRemovalStore: Sendable {
    /// Deletes the person's touch events and then the person, as one write.
    /// Returns the snapshot `restore` needs.
    func remove(_ person: Person) throws -> RemovedPerson

    /// Writes the snapshot back (upsert by id), as one write.
    func restore(_ removed: RemovedPerson) throws
}

/// Composes two repositories. Not atomic across them: for mock-backed tests
/// and any non-Core Data repositories. Production uses
/// `CoreDataPersonRemovalStore`.
struct RepositoryPersonRemovalStore: PersonRemovalStore {
    let personRepository: PersonRepository
    let touchEventRepository: TouchEventRepository

    func remove(_ person: Person) throws -> RemovedPerson {
        let snapshot = personRepository.fetch(id: person.id) ?? person
        let events = touchEventRepository.fetchAll(for: person.id)
        try touchEventRepository.batchDelete(ids: events.map(\.id))
        try personRepository.delete(id: person.id)
        return RemovedPerson(person: snapshot, touchEvents: events)
    }

    func restore(_ removed: RemovedPerson) throws {
        try personRepository.save(removed.person)
        if !removed.touchEvents.isEmpty {
            try touchEventRepository.batchSave(removed.touchEvents)
        }
    }
}
