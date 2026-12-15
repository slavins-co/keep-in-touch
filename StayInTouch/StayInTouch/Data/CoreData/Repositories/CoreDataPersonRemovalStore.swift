//
//  CoreDataPersonRemovalStore.swift
//  KeepInTouch
//
//  Removes or restores a person and their touch events in a single
//  `context.save()`. If the save fails the context is rolled back, so the
//  person and their history are either both gone or both still there.
//

import CoreData

// @unchecked Sendable: `context` is confined to its own queue - every access
// goes through `performAndWait`. No managed object escapes a perform block.
final class CoreDataPersonRemovalStore: PersonRemovalStore, @unchecked Sendable {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func remove(_ person: Person) throws -> RemovedPerson {
        let personId = person.id
        let removed: RemovedPerson
        do {
            removed = try context.performAndWait {
                let eventRequest: NSFetchRequest<TouchEventEntity> = TouchEventEntity.fetchRequest()
                eventRequest.predicate = NSPredicate(format: "personId == %@", personId as CVarArg)
                eventRequest.sortDescriptors = [NSSortDescriptor(key: "at", ascending: false)]
                eventRequest.shouldRefreshRefetchedObjects = true
                let eventEntities = try context.fetch(eventRequest)
                let events = eventEntities.map { $0.toDomain() }
                eventEntities.forEach { context.delete($0) }
                // Snapshot what is stored, not the caller's copy: a widget or
                // intent may have logged a touch since the screen loaded.
                let personRequest: NSFetchRequest<PersonEntity> = PersonEntity.fetchRequest()
                personRequest.shouldRefreshRefetchedObjects = true
                var snapshot = person
                personRequest.predicate = NSPredicate(format: "id == %@", personId as CVarArg)
                personRequest.fetchLimit = 1
                if let personEntity = try context.fetch(personRequest).first {
                    // Drop any cached copy, so both the snapshot and the delete
                    // work from the stored row.
                    context.refresh(personEntity, mergeChanges: false)
                    snapshot = personEntity.toDomain()
                    context.delete(personEntity)
                }
                do {
                    try context.save()
                } catch {
                    context.rollback()
                    throw error
                }
                return RemovedPerson(person: snapshot, touchEvents: events)
            }
        } catch {
            throw RepositoryError.deleteFailed(entity: "Person", id: personId, underlying: error)
        }
        WidgetRefresher.reloadAllTimelines()
        return removed
    }

    func restore(_ removed: RemovedPerson) throws {
        do {
            try context.performAndWait {
                let personEntity = try fetchExisting(
                    PersonEntity.fetchRequest(), id: removed.person.id
                ) ?? PersonEntity(context: context)
                personEntity.apply(removed.person)
                for event in removed.touchEvents {
                    let eventEntity = try fetchExisting(
                        TouchEventEntity.fetchRequest(), id: event.id
                    ) ?? TouchEventEntity(context: context)
                    eventEntity.apply(event)
                }
                do {
                    try context.save()
                } catch {
                    context.rollback()
                    throw error
                }
            }
        } catch {
            throw RepositoryError.saveFailed(entity: "Person", underlying: error)
        }
        WidgetRefresher.reloadAllTimelines()
    }

    /// Like `fetchEntityByID`, but a failed read throws instead of returning
    /// nil. Call only inside a `context` perform block.
    private func fetchExisting<Entity: NSManagedObject>(
        _ request: NSFetchRequest<Entity>, id: UUID
    ) throws -> Entity? {
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }
}
